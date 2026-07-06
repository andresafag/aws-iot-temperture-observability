#include <stdio.h>
#include <string.h>

#include "freertos/FreeRTOS.h"
#include "freertos/event_groups.h"
#include "freertos/task.h"

#include "esp_log.h"
#include "mqtt_client.h"

#include "aws_iot.h"

static const char *TAG = "aws_iot";

/* -----------------------------------------------------------------------
 * Certificates embedded at build time by CMakeLists.txt EMBED_TXTFILES.
 * The linker exports these as byte arrays with the variable names derived
 * from the file paths: main/certs/X → _binary_X_start / _binary_X_end
 * ----------------------------------------------------------------------- */
extern const uint8_t aws_root_ca_pem_start[]   asm("_binary_aws_root_ca_pem_start");
extern const uint8_t aws_root_ca_pem_end[]     asm("_binary_aws_root_ca_pem_end");
extern const uint8_t device_crt_start[]        asm("_binary_device_crt_start");
extern const uint8_t device_crt_end[]          asm("_binary_device_crt_end");
extern const uint8_t device_key_start[]        asm("_binary_device_key_start");
extern const uint8_t device_key_end[]          asm("_binary_device_key_end");

/* -----------------------------------------------------------------------
 * Internal state
 * ----------------------------------------------------------------------- */
#define MQTT_CONNECTED_BIT  BIT0
#define MQTT_FAILED_BIT     BIT1

static EventGroupHandle_t   s_mqtt_event_group = NULL;
static esp_mqtt_client_handle_t s_client        = NULL;

/* -----------------------------------------------------------------------
 * MQTT event handler
 * ----------------------------------------------------------------------- */
static void mqtt_event_handler(void *handler_args, esp_event_base_t base,
                                int32_t event_id, void *event_data)
{
    esp_mqtt_event_handle_t event = (esp_mqtt_event_handle_t)event_data;

    switch ((esp_mqtt_event_id_t)event_id) {

        case MQTT_EVENT_CONNECTED:
            ESP_LOGI(TAG, "MQTT connected to AWS IoT Core");
            xEventGroupSetBits(s_mqtt_event_group, MQTT_CONNECTED_BIT);
            break;

        case MQTT_EVENT_DISCONNECTED:
            ESP_LOGW(TAG, "MQTT disconnected – will auto-reconnect");
            xEventGroupClearBits(s_mqtt_event_group, MQTT_CONNECTED_BIT);
            break;

        case MQTT_EVENT_PUBLISHED:
            ESP_LOGD(TAG, "Message published, msg_id=%d", event->msg_id);
            break;

        case MQTT_EVENT_ERROR:
            ESP_LOGE(TAG, "MQTT error type: %d", event->error_handle->error_type);
            if (event->error_handle->error_type == MQTT_ERROR_TYPE_TCP_TRANSPORT) {
                ESP_LOGE(TAG, "  TLS error: 0x%x", event->error_handle->esp_tls_last_esp_err);
                ESP_LOGE(TAG, "  TLS flags: 0x%x", event->error_handle->esp_tls_stack_err);
            }
            xEventGroupSetBits(s_mqtt_event_group, MQTT_FAILED_BIT);
            break;

        default:
            ESP_LOGD(TAG, "Unhandled MQTT event id: %"PRId32, event_id);
            break;
    }
}

/* -----------------------------------------------------------------------
 * Public API
 * ----------------------------------------------------------------------- */

esp_err_t aws_iot_init(void)
{
    if (s_client != NULL) {
        ESP_LOGW(TAG, "aws_iot_init() called more than once – skipping");
        return ESP_OK;
    }

    s_mqtt_event_group = xEventGroupCreate();
    if (s_mqtt_event_group == NULL) {
        ESP_LOGE(TAG, "Failed to create MQTT event group");
        return ESP_ERR_NO_MEM;
    }

    /* Build the broker URI: mqtts://<endpoint>:<port> */
    char broker_uri[192];
    snprintf(broker_uri, sizeof(broker_uri),
             "mqtts://%s:%d",
             CONFIG_AWS_IOT_ENDPOINT,
             CONFIG_AWS_IOT_PORT);

    ESP_LOGI(TAG, "Connecting to %s", broker_uri);

    const esp_mqtt_client_config_t mqtt_cfg = {
        .broker = {
            .address.uri = broker_uri,
            .verification = {
                /* Server certificate (Amazon Root CA) */
                .certificate     = (const char *)aws_root_ca_pem_start,
                .certificate_len = (size_t)(aws_root_ca_pem_end - aws_root_ca_pem_start),
            },
        },
        .credentials = {
            /* Device identity */
            .client_id = CONFIG_AWS_IOT_THING_NAME,
            .authentication = {
                /* Client certificate */
                .certificate     = (const char *)device_crt_start,
                .certificate_len = (size_t)(device_crt_end - device_crt_start),
                /* Client private key */
                .key             = (const char *)device_key_start,
                .key_len         = (size_t)(device_key_end - device_key_start),
            },
        },
        .session = {
            /* AWS IoT Core drops connections with keepalive > 1200 s */
            .keepalive = 60,
            /* Clean session so subscriptions don't accumulate on reconnect */
            .disable_clean_session = false,
        },
        .network = {
            /* Reconnect automatically after 5 s */
            .reconnect_timeout_ms = 5000,
        },
    };

    s_client = esp_mqtt_client_init(&mqtt_cfg);
    if (s_client == NULL) {
        ESP_LOGE(TAG, "esp_mqtt_client_init() failed");
        return ESP_FAIL;
    }

    ESP_ERROR_CHECK(esp_mqtt_client_register_event(
        s_client, ESP_EVENT_ANY_ID, mqtt_event_handler, NULL));

    ESP_ERROR_CHECK(esp_mqtt_client_start(s_client));

    /* Wait until connected or error (no timeout – will block until network
     * is available; add a timeout here if needed for production firmware) */
    EventBits_t bits = xEventGroupWaitBits(
        s_mqtt_event_group,
        MQTT_CONNECTED_BIT | MQTT_FAILED_BIT,
        pdFALSE,   /* don't clear on exit */
        pdFALSE,   /* wait for ANY bit */
        portMAX_DELAY);

    if (bits & MQTT_CONNECTED_BIT) {
        ESP_LOGI(TAG, "AWS IoT Core MQTT session established");
        return ESP_OK;
    }

    ESP_LOGE(TAG, "Failed to connect to AWS IoT Core (TLS/network error)");
    return ESP_FAIL;
}

esp_err_t aws_iot_publish(int temperature, int humidity)
{
    if (s_client == NULL) {
        ESP_LOGE(TAG, "aws_iot_publish() called before aws_iot_init()");
        return ESP_ERR_INVALID_STATE;
    }

    /* Check connection state before attempting to publish */
    EventBits_t bits = xEventGroupGetBits(s_mqtt_event_group);
    if (!(bits & MQTT_CONNECTED_BIT)) {
        ESP_LOGW(TAG, "MQTT not connected – skipping publish");
        return ESP_FAIL;
    }

    /* Build JSON payload:
     * {"device":"iot-sensor-device","temperature":25,"humidity":60} */
    char payload[128];
    int len = snprintf(payload, sizeof(payload),
                       "{\"device\":\"%s\","
                       "\"temperature\":%d,"
                       "\"humidity\":%d}",
                       CONFIG_AWS_IOT_THING_NAME,
                       temperature,
                       humidity);

    if (len < 0 || len >= (int)sizeof(payload)) {
        ESP_LOGE(TAG, "Payload buffer overflow");
        return ESP_ERR_INVALID_SIZE;
    }

    int msg_id = esp_mqtt_client_publish(
        s_client,
        CONFIG_AWS_IOT_TOPIC,
        payload,
        len,
        1,      /* QoS 1 – at-least-once delivery */
        0);     /* retain = false */

    if (msg_id < 0) {
        ESP_LOGE(TAG, "esp_mqtt_client_publish() failed (msg_id=%d)", msg_id);
        return ESP_FAIL;
    }

    ESP_LOGI(TAG, "Published to '%s': %s (msg_id=%d)",
             CONFIG_AWS_IOT_TOPIC, payload, msg_id);
    return ESP_OK;
}

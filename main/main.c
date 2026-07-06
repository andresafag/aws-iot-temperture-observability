#include <stdio.h>

#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#include "driver/gpio.h"
#include "esp_log.h"
#include "rom/ets_sys.h"
#include "nvs_flash.h"

#include "wifi.h"
#include "aws_iot.h"

#define DHT_GPIO GPIO_NUM_23   /* Physical data pin */

static const char *TAG = "DHT11_Module";

/* -----------------------------------------------------------------------
 * Precision delay running from RAM to avoid CPU cache misses
 * ----------------------------------------------------------------------- */
static inline void IRAM_ATTR precise_delay_us(uint32_t us)
{
    ets_delay_us(us);
}

/* Fast pin read from RAM */
static inline int IRAM_ATTR read_pin_fast(void)
{
    return gpio_get_level(DHT_GPIO);
}

/* -----------------------------------------------------------------------
 * DHT11 helpers
 * ----------------------------------------------------------------------- */
static int wait_for_state(int state, int timeout_us)
{
    int us = 0;
    while (read_pin_fast() != state) {
        if (us >= timeout_us) return -1;
        precise_delay_us(1);
        us++;
    }
    return us;
}

static esp_err_t read_dht11(int *temperature, int *humidity)
{
    uint8_t data[5] = {0, 0, 0, 0, 0};

    /* Configure pin as output initially to send start signal.
     * Disabled internal pull-up since 3-pin modules have an onboard 10k resistor. */
    gpio_config_t io_conf = {
        .pin_bit_mask  = (1ULL << DHT_GPIO),
        .mode          = GPIO_MODE_OUTPUT,
        .pull_up_en    = GPIO_PULLUP_DISABLE,
        .pull_down_en  = GPIO_PULLDOWN_DISABLE,
        .intr_type     = GPIO_INTR_DISABLE,
    };
    gpio_config(&io_conf);

    /* Critical section: block context switching during the timing-sensitive
     * bit-banging protocol */
    portMUX_TYPE myMutex = portMUX_INITIALIZER_UNLOCKED;
    portENTER_CRITICAL(&myMutex);

    /* Host start signal: pull LOW for 20 ms */
    gpio_set_level(DHT_GPIO, 0);
    precise_delay_us(20000);

    /* Switch to input mode directly. The 3-pin module's onboard resistor 
     * pulls the line HIGH. The DHT11 will then take control and drop it LOW. */
    gpio_set_direction(DHT_GPIO, GPIO_MODE_INPUT);

    /* Wait for DHT11 response handshake: LOW → HIGH → LOW */
    if (wait_for_state(0, 100) < 0) { portEXIT_CRITICAL(&myMutex); return ESP_ERR_TIMEOUT; }
    if (wait_for_state(1, 100) < 0) { portEXIT_CRITICAL(&myMutex); return ESP_ERR_TIMEOUT; }
    if (wait_for_state(0, 100) < 0) { portEXIT_CRITICAL(&myMutex); return ESP_ERR_TIMEOUT; }

    /* Read 40 bits */
    for (int i = 0; i < 40; i++) {
        if (wait_for_state(1, 100) < 0)            { portEXIT_CRITICAL(&myMutex); return ESP_FAIL; }
        int high_time = wait_for_state(0, 100);
        if (high_time < 0)                         { portEXIT_CRITICAL(&myMutex); return ESP_FAIL; }
        if (high_time > 40) {
            data[i / 8] |= (1 << (7 - (i % 8)));  /* long pulse = '1' bit */
        }
    }

    portEXIT_CRITICAL(&myMutex);

    /* Verify checksum */
    if (data[4] != ((data[0] + data[1] + data[2] + data[3]) & 0xFF)) {
        return ESP_ERR_INVALID_CRC;
    }

    *humidity    = data[0];
    *temperature = data[2];
    return ESP_OK;
}

/* -----------------------------------------------------------------------
 * Main
 * ----------------------------------------------------------------------- */
void app_main(void)
{
    int temperature = 0;
    int humidity    = 0;

    /* ── 1. Non-volatile storage (required by Wi-Fi driver) ── */
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ret = nvs_flash_init();
    }
    ESP_ERROR_CHECK(ret);

    /* ── 2. Wi-Fi: start driver then block until IP is assigned ── */
    wifi_init_sta();
    wifi_wait_connected();

    /* ── 3. AWS IoT Core: TLS handshake + MQTT CONNECT ── */
    ESP_ERROR_CHECK(aws_iot_init());

    /* ── 4. Sensor warm-up ── */
    ESP_LOGI(TAG, "Initializing DHT11 – waiting 4 s for sensor boot...");
    vTaskDelay(pdMS_TO_TICKS(4000));

    /* ── 5. Main loop ── */
    while (1) {
        esp_err_t rc = read_dht11(&temperature, &humidity);

        if (rc == ESP_OK) {
            ESP_LOGI(TAG, "Read OK → Temp: %d °C | Humidity: %d %%",
                     temperature, humidity);

            /* Publish to AWS IoT Core; log but don't abort on failure */
            if (aws_iot_publish(temperature, humidity) != ESP_OK) {
                ESP_LOGW(TAG, "IoT publish failed – will retry next cycle");
            }
        } else {
            ESP_LOGW(TAG, "DHT11 read failed (err=0x%x) – check GPIO %d wiring",
                     rc, DHT_GPIO);
        }

        /* DHT11 minimum sampling interval is 1 s; 2.5 s gives comfortable margin */
        vTaskDelay(pdMS_TO_TICKS(2500));
    }
}
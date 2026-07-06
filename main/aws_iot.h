#ifndef AWS_IOT_H
#define AWS_IOT_H

#include "esp_err.h"

/**
 * @brief Initialise the MQTT client and connect to AWS IoT Core.
 *
 * Must be called AFTER wifi_wait_connected() so the network stack is ready.
 * Blocks until the MQTT session is established (or aborts on fatal error).
 *
 * @return ESP_OK on success, or an error code on failure.
 */
esp_err_t aws_iot_init(void);

/**
 * @brief Publish a temperature/humidity reading to the IoT topic.
 *
 * Serialises the values into a JSON payload and publishes it at QoS 1.
 * Requires aws_iot_init() to have succeeded first.
 *
 * @param temperature  Temperature reading in whole degrees Celsius.
 * @param humidity     Relative humidity in whole percent.
 * @return ESP_OK on success, ESP_FAIL if the client is not connected.
 */
esp_err_t aws_iot_publish(int temperature, int humidity);

#endif /* AWS_IOT_H */

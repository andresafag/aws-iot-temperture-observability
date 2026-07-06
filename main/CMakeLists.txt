# main/CMakeLists.txt

idf_component_register(
    SRCS
        "main.c"
        "wifi.c"
        "aws_iot.c"

    INCLUDE_DIRS
        "."

    # Embed the three certificate/key files as read-only byte arrays.
    # CMake derives the C symbol names from the file paths:
    #   certs/aws_root_ca.pem  →  _binary_aws_root_ca_pem_start / _end
    #   certs/device.crt       →  _binary_device_crt_start      / _end
    #   certs/device.key       →  _binary_device_key_start      / _end
    EMBED_TXTFILES
        "certs/aws_root_ca.pem"
        "certs/device.crt"
        "certs/device.key"

    REQUIRES
        nvs_flash
        esp_wifi
        esp_event
        esp_netif

    PRIV_REQUIRES
        esp_driver_gpio
        esp-tls
)

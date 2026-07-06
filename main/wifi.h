#ifndef WIFI_CONNECT_H
#define WIFI_CONNECT_H

/**
 * @brief Initialise Wi-Fi in station mode and begin connecting.
 *
 * Starts the Wi-Fi driver and event loop. Returns immediately after
 * the driver is started; the connection happens asynchronously.
 * Call wifi_wait_connected() to block until an IP address is assigned.
 */
void wifi_init_sta(void);

/**
 * @brief Block until the station has obtained an IP address.
 *
 * Safe to call from any task after wifi_init_sta(). Returns immediately
 * if the IP is already assigned. Blocks indefinitely on connection loss
 * until the network comes back and a new IP is received.
 */
void wifi_wait_connected(void);

#endif /* WIFI_CONNECT_H */

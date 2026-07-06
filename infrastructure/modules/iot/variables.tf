variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "iot_thing_name" {
  description = "Name of the IoT Thing"
  type        = string
  default     = "iot-sensor-device"
}

variable "iot_policy_name" {
  description = "Name of the IoT policy"
  type        = string
  default     = "iot-sensor-policy"
}

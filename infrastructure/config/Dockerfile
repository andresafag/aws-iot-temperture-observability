# Dockerfile – CloudWatch Exporter
# Based on the official Prometheus CloudWatch Exporter
# https://github.com/prometheus/cloudwatch_exporter
#
# Build context: infrastructure/config/
# The exporter config is baked in; override at runtime by mounting a volume.

FROM prom/cloudwatch-exporter:latest

# Copy the exporter config into the image
COPY cloudwatch-exporter.yml /config/config.yml

# Expose the metrics port
EXPOSE 9106

# The official image entrypoint is:
#   java -jar /jar/cloudwatch_exporter.jar <port>
# The config path is a positional argument after the port, not a --flag.
CMD ["/config/config.yml"]

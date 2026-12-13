ARG BUILD_FROM=ghcr.io/tbphp/gpt-load:2
FROM $BUILD_FROM

USER root
RUN apk add --no-cache jq su-exec

COPY run.sh /run.sh
RUN chmod +x /run.sh

ENTRYPOINT ["/run.sh"]
CMD []

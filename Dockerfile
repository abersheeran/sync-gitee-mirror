FROM ubuntu:24.04

RUN apt-get update && apt-get install -y --no-install-recommends git git-lfs python3-full python3-pip ca-certificates && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
COPY py-scripts /py-scripts
COPY action.yml /action.yml
RUN chmod 755 /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]

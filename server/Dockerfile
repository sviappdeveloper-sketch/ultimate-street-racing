# Builds the headless game server from this repository.  docker build -f server/Dockerfile .
FROM debian:bookworm-slim AS build
ARG GODOT=4.5.1-stable
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp
RUN curl -fsSLo g.zip https://github.com/godotengine/godot-builds/releases/download/${GODOT}/Godot_v${GODOT}_linux.x86_64.zip \
 && unzip -q g.zip && mv Godot_v${GODOT}_linux.x86_64 /usr/local/bin/godot \
 && curl -fsSLo t.tpz https://github.com/godotengine/godot-builds/releases/download/${GODOT}/Godot_v${GODOT}_export_templates.tpz \
 && mkdir -p /root/.local/share/godot/export_templates/4.5.1.stable \
 && unzip -qoj t.tpz templates/linux_release.x86_64 templates/linux_debug.x86_64 templates/version.txt -d /root/.local/share/godot/export_templates/4.5.1.stable && rm g.zip t.tpz
COPY . /src
WORKDIR /src
RUN mkdir -p builds/server && godot --headless --import && godot --headless --export-release Server builds/server/usr-server.x86_64 && test -s builds/server/usr-server.x86_64

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libfontconfig1 && rm -rf /var/lib/apt/lists/* && useradd -m usr
COPY --from=build /src/builds/server/usr-server.x86_64 /usr/local/bin/usr-server
USER usr
ENV PORT=8080
EXPOSE 8080
CMD ["usr-server", "--headless", "--", "--server"]

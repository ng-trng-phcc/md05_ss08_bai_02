#!/usr/bin/env bash
set -Eeuo pipefail

single_tag=${SINGLE_TAG:-rikkei-ss08-bai02-user-service:single-stage}
multi_tag=${MULTI_TAG:-rikkei-ss08-bai02-user-service:multi-stage}
prefix="rikkei-ss08-bai02-verify-$$"

run() {
  local image=$1
  local entrypoint=$2
  shift 2
  docker run --rm --name "$prefix" --network none --entrypoint "$entrypoint" "$image" "$@"
}

printf '%s\n' '== Multi-stage Java runtime =='
run "$multi_tag" java -version
printf '%s\n' '== Multi-stage JAR =='
run "$multi_tag" sh -c 'test -s /app/app.jar && ls -lh /app/app.jar'
printf '%s\n' '== Multi-stage source/build-tool exclusion =='
run "$multi_tag" sh -c 'test ! -e /app/src && test ! -e /app/gradlew && test ! -e /app/build.gradle && printf "%s\n" "raw source and Gradle files absent"'
printf '%s\n' '== Multi-stage compiler check =='
run "$multi_tag" sh -ec 'if command -v javac; then exit 1; fi; test ! -e /opt/java/openjdk/bin/javac; test ! -e /app/gradle; test ! -e /root/.gradle; echo "javac and Gradle absent as expected"'
printf '%s\n' '== Image configuration =='
docker image inspect "$multi_tag" --format 'WorkingDir={{.Config.WorkingDir}} Entrypoint={{json .Config.Entrypoint}} ExposedPorts={{json .Config.ExposedPorts}}'
[[ $(docker image inspect "$multi_tag" --format '{{.Config.WorkingDir}}') == /app ]]
[[ $(docker image inspect "$multi_tag" --format '{{json .Config.Entrypoint}}') == '["java","-jar","app.jar"]' ]]
[[ $(docker image inspect "$multi_tag" --format '{{json .Config.ExposedPorts}}') == '{"8080/tcp":{}}' ]]
[[ $(docker image inspect "$multi_tag" --format '{{.Config.User}}') == '10001:10001' ]]
run "$multi_tag" sh -ec 'test "$(id -u)" = 10001; id'
printf '%s\n' '== Single-stage contrast =='
run "$single_tag" sh -c 'test -e /app/src && test -e /app/gradlew && test -e /app/build.gradle && command -v javac >/dev/null && printf "%s\n" "source, Gradle files and javac present"'

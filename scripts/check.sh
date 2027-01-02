#!/usr/bin/env bash
set -euo pipefail
. ./upstream.env
test "$(go env GOVERSION)" = go1.27.3
test "$(go env GOOS)/$(go env GOARCH)" = linux/amd64
rev=$(git rev-parse HEAD)
mkdir -p work/image dist
for repo in OpenList OpenList-Frontend; do
  sha=$UPSTREAM
  if [[ $repo = OpenList-Frontend ]]; then sha=$WEB; fi
  archive="dist/$repo-$sha.tar.gz"
  if [[ ! -e "$archive" ]]; then
    git clone --depth 1 --single-branch --branch "$VERSION" "https://github.com/OpenListTeam/$repo.git" "work/$repo"
    test "$(git -C "work/$repo" rev-parse HEAD)" = "$sha"
    git -C "work/$repo" archive --format=tar.gz HEAD > "$archive"
  fi
done
mkdir work/src
tar -xzf "dist/OpenList-$UPSTREAM.tar.gz" -C work/src
cd work/src
git init --quiet
git apply --check ../../patches/*.patch
git apply ../../patches/*.patch
test -s server/handles/batch.go
web="../../dist/openlist-frontend-dist-$VERSION.tar.gz"
if [[ ! -e "$web" ]]; then
  curl -fsSL --retry 3 "https://github.com/OpenListTeam/OpenList-Frontend/releases/download/$VERSION/openlist-frontend-dist-$VERSION.tar.gz" -o "$web"
fi
echo "$WEB_SHA256  $web" | sha256sum -c -
tar -xzf "$web" -C public/dist
test -s public/dist/index.html
export GOTOOLCHAIN=local
# 使用 go.sum 校验的固定 SDK 副本，保持共享模块缓存只读。
sdk=github.com/OpenListTeam/115-sdk-go
test "$(go list -mod=readonly -m -f '{{.Version}}' "$sdk")" = v0.2.6
sdk_dir=$(go mod download -json "$sdk" | jq -er '.Dir')
mkdir ../sdk
cp -R "$sdk_dir/." ../sdk/
chmod -R u+w ../sdk
(
  cd ../sdk
  git init --quiet
  git apply --check ../../sdk-115.patch
  git apply ../../sdk-115.patch
  go test -mod=readonly . -run '^TestOfflineTaskListRespUnmarshalFractionalPercentDone$'
)
go mod edit -replace "$sdk=../sdk"
go test -mod=readonly -tags=jsoniter ./internal/offline_download/115_open ./internal/offline_download/tool ./drivers/115_open ./drivers/strm ./internal/op ./server/handles
conf=github.com/OpenListTeam/OpenList/v4/internal/conf
flags="-w -s -X $conf.Version=$VERSION -X $conf.WebVersion=$VERSION -X $conf.GitCommit=$rev -X $conf.GitAuthor=OpenList-Enhanced"
CGO_ENABLED=1 CC=musl-gcc go build -buildvcs=false -trimpath -mod=readonly -tags=jsoniter \
  -ldflags="-linkmode external -extldflags '-static -fpic' $flags" -o ../image/openlist .
go mod verify
cd ../..
docker build --platform linux/amd64 --iidfile work/image.id \
  --build-arg BASE="$BASE" --build-arg BASE_NAME="${BASE%@*}" --build-arg BASE_DIGEST="${BASE#*@}" \
  --build-arg UPSTREAM="$UPSTREAM" --build-arg REVISION="$rev" --build-arg RELEASE="${RELEASE:-test}" \
  -f Dockerfile work/image
image=$(cat work/image.id)
docker run --rm --network none "$image" /entrypoint.sh version | grep -Fx "Version: $VERSION"
# Run a disposable empty server with no outbound networking or host mounts.
id=$(docker run --rm --detach --network none --tmpfs /opt/openlist/data:uid=1001,gid=1001,mode=0700 "$image")
trap 'docker stop "$id" >/dev/null' EXIT
for i in {1..60}; do
  if docker exec "$id" wget -qO- http://127.0.0.1:5244/api/public/settings | jq -e '.code==200' >/dev/null; then break; fi
  sleep 1
done
docker exec "$id" wget -qO- http://127.0.0.1:5244/api/public/settings | jq -e '.code==200' >/dev/null
docker exec "$id" wget -qO- --header='Content-Type: application/json' --post-data='{"path":"/example"}' \
  http://127.0.0.1:5244/api/admin/scan/batch | jq -e '.code==401 or .code==403' >/dev/null
docker exec "$id" wget -qO- --header='Content-Type: application/json' --post-data='{"path":"/example"}' \
  http://127.0.0.1:5244/api/admin/scan/batch/units | jq -e '.code==401 or .code==403' >/dev/null

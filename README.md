# OpenList Enhanced

Independent linux/amd64 build of [OpenList](https://github.com/OpenListTeam/OpenList). The distribution adds a synchronous admin scan for shallow 115 Open trees with one matching local STRM storage in Update mode. Regular API requests and background scans keep their usual behavior. No schedules or new credentials are required.

## Using a release

Check the [published release](https://github.com/fjzhangZzzzzz/openlist-enhanced/releases/latest), verify SHA256SUMS and the registry manifest, and use the digest in release.json. The image retains the base image's entrypoint, UID, data directory and web UI. Back up your data and check upstream migrations before upgrading.

```bash
ref=$(jq -er '.image + "@" + .digest' release.json)
docker pull "$ref"
gh attestation verify "oci://$ref" --repo fjzhangZzzzzz/openlist-enhanced
```

## Batch scan

Send an authenticated administrator `POST /api/admin/scan/batch` with JSON such as `{"path":"/cloud/library","refresh":false}`. The canonical absolute path must equal the configured STRM source. The default is a read-only comparison. Set `refresh` to true to generate STRM and configured sidecar files synchronously. The operation shares the manual scan reservation, progress counter and stop action. Disconnects cancel pending work. The driver uses its configured SDK client, page size and rate limiter.

The usual response envelope contains `data.content`, an array of directory records with `path`, `total` and `content`. Each entry contains `name`, `is_dir`, `size` and `hash_info`. `data.total` counts records, `obj_count` counts entries and `is_done` marks completion. No signed links or provider tokens are returned.

Two fresh passes compare parent and file identities, names, sizes and SHA1 values. The endpoint handles files directly under the root or one level below it. More complex parent maps, empty children and listings over 5,000 items use code 501 before writing. Only that result allows immediate fallback to ordinary traversal. Busy, ambiguous, changing, unavailable or interrupted scans fail closed. A write error can leave partial local output. Always check generated files and independently verify missing sources before removal. The provider offers no transactional snapshot. Nested empty directories can be invisible in recursive file listings. The batch path never prunes local data or inserts inferred directories into the normal listing cache.

## Corresponding source and license

Use 4.2.10-r2 or newer for refresh. Starting with r2, a new local file is installed by rename only after checking its length and, for downloaded sidecars, its SHA1. Existing destinations are screened for links and collisions. The operation is atomic per file. An interruption can leave completed files from this run in place.

OpenList Enhanced modifies OpenList under the GNU Affero General Public License v3. See [LICENSE](LICENSE), the [patch](patches/0001-batch-scan.patch), [pinned upstream inputs](upstream.env) and [build script](scripts/check.sh). Original notices remain in the upstream source tree. Each release provides the upstream server, frontend source and distribution, this project's sources and build instructions. The base image and third-party dependencies retain their respective licenses.

Build in a fresh Linux amd64 checkout with Go 1.27.3, musl-tools, Git, curl, jq and Docker. Run `bash scripts/check.sh`. To reuse the published upstream inputs, place their archives in `dist/` first. The script applies the patch, runs scoped Go tests, builds the server with the pinned UI and smoke-tests a disposable image with no network access. Release tags follow `v<upstream>-r<revision>`. The server API retains its upstream version.

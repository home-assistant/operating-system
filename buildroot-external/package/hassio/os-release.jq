# Quote values so /etc/os-release can be sourced by a shell
def quote: "\"" + gsub("(?<c>[\\\\\"$`])"; "\\\(.c)") + "\"";

(.images.supervisor | gsub("{arch}"; $arch)) as $image
# A version file used only at build time can't name another Supervisor image
# because the device takes Supervisor updates from the upstream version file.
| if $version_url == "" and .images.supervisor != "ghcr.io/home-assistant/{arch}-hassio-supervisor" then
    error("images.supervisor in the version file needs an http(s) BR2_PACKAGE_HASSIO_VERSION_URL")
  else . end
| "SUPERVISOR_IMAGE=\($image | quote)",
  (select($version_url != "") | "SUPERVISOR_VERSION_URL=\($version_url | quote)"),
  (select($os_update_repo != "") | "SUPERVISOR_OS_UPDATE_REPO=\($os_update_repo | quote)")

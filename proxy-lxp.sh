#!/bin/bash

usage() {
    >&2 echo -e "VLESS-XHTTP-PLAIN proxy builder"
    >&2 echo -e "Usage: proxy-lxp <id@domain.com:80:/webpath>[,mode=packet-up|stream-up|stream-one][,dl=<dlhost>[:<dlport>]]"
}

if [ -z "$1" ]; then
    >&2 echo -e "Missing command options.\n"
    usage; exit 1
fi

# id@domain.com:443:/webpath,mode=packet-up,dl=dlhost.com:443
args=(`echo $1 |tr ',' ' '`)
dest="${args[0]}"
for ext_opt in "${args[@]}"
do
    kv=(`echo $ext_opt |tr '=' ' '`)
    case "${kv[0]}" in
        dl)
            dlvs=(`echo ${kv[1]} |tr ':' ' '`)
            dlhost="${dlvs[0]}"
            dlport="${dlvs[1]}"
            ;;
        m|mode)
            case "${kv[1]}" in
                pu|packet-up) mode="packet-up" ;;
                su|stream-up) mode="stream-up" ;;
                so|stream-one) mode="stream-one" ;;
                *) >&2 echo "Unknown mode: ${kv[1]}"; exit 1 ;;
            esac
            ;;
    esac
done
# id@domain.com:443:/webpath
options=(`echo $dest |tr '@' ' '`)
id="${options[0]}"
options=(`echo ${options[1]} |tr ':' ' '`)
host="${options[0]}"
port="${options[1]}"
path="${options[2]}"

if [ -z "${id}" ]; then >&2 echo -e "Error: id undefined.\n"; usage; exit 1; fi

if [ -z "${host}" ]; then >&2 echo -e "Error: destination host undefined.\n"; usage; exit 1; fi

if [ -z "${port}" ]; then port=80; fi

if ! [ "${port}" -eq "${port}" ] 2>/dev/null; then >&2 echo -e "Port number must be numeric.\n"; exit 1; fi

if [ -n "${dlhost}" ]; then
    if [ -z "${dlport}" ]; then dlport="${port}"; fi
    if ! [ "${dlport}" -eq "${dlport}" ] 2>/dev/null; then >&2 echo -e "Download port must be numeric.\n"; exit 1; fi
    if [ "${mode}" = "stream-one" ]; then >&2 echo -e "Error: dl= can not be used with mode=stream-one.\n"; exit 1; fi
fi

# User settings
Jusers=`jq -nc --arg uuid "${id}" '. += {"id":$uuid,"encryption":"none","level":0}'`

# Vnext settings
Jvnext=`jq -nc --arg host "${host}" --arg port "${port}" --argjson juser "${Jusers}" \
'. += {"address":$host,"port":($port|tonumber),"users":[$juser]}' `

# Stream Settings
JstreamSettings=`jq -nc --arg path "${path}" \
'. += {"network":"xhttp","security":"none","xhttpSettings":{"path":$path}}' `
JstreamSettings=$(echo "${JstreamSettings}" | jq -c --arg mode "${mode}" \
  'if $mode != "" then .xhttpSettings.mode = $mode else . end')

# downloadSettings
if [ -n "${dlhost}" ]; then
    JstreamSettings=$(echo "${JstreamSettings}" | jq -c --arg dlhost "${dlhost}" --arg dlport "${dlport}" \
    '.xhttpSettings.downloadSettings = ({"address":$dlhost,"port":($dlport|tonumber)} + del(.xhttpSettings.mode))')
fi

Jproxy=`jq -nc --arg host "${host}" --argjson jvnext "${Jvnext}" --argjson jstreamSettings "${JstreamSettings}" \
'. += { "tag":"proxy","protocol":"vless","settings":{"vnext":[$jvnext]},"streamSettings":$jstreamSettings}' `

echo "$Jproxy"
exit 0

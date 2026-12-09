#!/bin/bash

usage() {
    >&2 echo -e "VLESS-XHTTP-TLS proxy builder"
    >&2 echo -e "Usage: proxy-lxt <id@domain.com:443:/webpath>[,fingerprint=chrome][,alpn=h3][,mode=packet-up|stream-up|stream-one][,dl=<dlhost>[:<dlport>][,dlalpn=h3]]"
}

if [ -z "$1" ]; then
    >&2 echo -e "Missing command options.\n"
    usage; exit 1
fi

# id@domain.com:443:/webpath,fingerprint=chrome,mode=packet-up,dl=dlhost.com,dlalpn=h3
args=(`echo $1 |tr ',' ' '`)
dest="${args[0]}"
for ext_opt in "${args[@]}"
do
    kv=(`echo $ext_opt |tr '=' ' '`)
    case "${kv[0]}" in
        a|alpn)
            ALPN+=("${kv[1]}")
            ;;
        dl)
            dlvs=(`echo ${kv[1]} |tr ':' ' '`)
            dlhost="${dlvs[0]}"
            dlport="${dlvs[1]}"
            ;;
        dlalpn)
            DLALPN+=("${kv[1]}")
            ;;
        f|fingerprint)
            fingerprint="${kv[1]}"
            ;;
        m|mode)
            case "${kv[1]}" in
                pu|packet-up) mode="packet-up" ;;
                su|stream-up) mode="stream-up" ;;
                so|stream-one) mode="stream-one" ;;
                *) >&2 echo "Unknown mode: ${kv[1]}"; exit 1 ;;
            esac
            ;;
        s|serverName)
            serverName="${kv[1]}"
            ;;
    esac
done
options=(`echo $dest |tr '@' ' '`)
id="${options[0]}"
options=(`echo ${options[1]} |tr ':' ' '`)
host="${options[0]}"
port="${options[1]}"
path="${options[2]}"

if [ -z "${fingerprint}" ]; then fingerprint="chrome"; fi

if [ -z "${id}" ]; then >&2 echo -e "Error: id undefined.\n"; usage; exit 1; fi

if [ -z "${host}" ]; then >&2 echo -e "Error: destination host undefined.\n"; usage; exit 1; fi

if [ -z "${port}" ]; then port=443; fi

if ! [ "${port}" -eq "${port}" ] 2>/dev/null; then >&2 echo -e "Port number must be numeric.\n"; exit 1; fi

if [ -n "${dlhost}" ]; then
    if [ -z "${dlport}" ]; then dlport="${port}"; fi
    if ! [ "${dlport}" -eq "${dlport}" ] 2>/dev/null; then >&2 echo -e "Download port must be numeric.\n"; exit 1; fi
    if [ "${mode}" = "stream-one" ]; then >&2 echo -e "Error: dl= can not be used with mode=stream-one.\n"; exit 1; fi
fi

if [ -z "${dlhost}" ] && [ ${#DLALPN[@]} -gt 0 ]; then >&2 echo "Warning: dlalpn= ignored without dl="; fi

# User settings
Jusers=`jq -nc --arg uuid "${id}" '. += {"id":$uuid,"encryption":"none","level":0}'`

# Vnext settings
Jvnext=`jq -nc --arg host "${host}" --arg port "${port}" --argjson juser "${Jusers}" \
'. += {"address":$host,"port":($port|tonumber),"users":[$juser]}' `

# Stream Settings
Jalpn=$(printf '%s\n' "${ALPN[@]}" | jq -R 'select(length > 0)' | jq -sc)
JstreamSettings=`jq -nc --arg serverName "${serverName}" --arg fingerprint "${fingerprint}" --arg path "${path}" --argjson Jalpn "${Jalpn}" \
'. += {"network":"xhttp","security":"tls","tlsSettings":{"serverName":$serverName,"fingerprint":$fingerprint,"alpn":$Jalpn},"xhttpSettings":{"path":$path}}' `
JstreamSettings=$(echo "${JstreamSettings}" | jq -c 'if .tlsSettings.alpn == [] then del(.tlsSettings.alpn) else . end')
JstreamSettings=$(echo "${JstreamSettings}" | jq -c --arg mode "${mode}" \
  'if $mode != "" then .xhttpSettings.mode = $mode else . end')

# downloadSettings
Jdlalpn=$(printf '%s\n' "${DLALPN[@]}" | jq -R 'select(length > 0)' | jq -sc)
if [ -n "${dlhost}" ]; then
    JstreamSettings=$(echo "${JstreamSettings}" | jq -c --arg dlhost "${dlhost}" --arg dlport "${dlport}" \
      --arg sni "${serverName:-$host}" --argjson Jdlalpn "${Jdlalpn}" \
    '.xhttpSettings.downloadSettings = ({"address":$dlhost,"port":($dlport|tonumber)}
      + (del(.xhttpSettings.mode) | .tlsSettings.serverName = $sni
         | if $Jdlalpn != [] then .tlsSettings.alpn = $Jdlalpn else . end))')
fi

Jproxy=`jq -nc --arg host "${host}" --argjson jvnext "${Jvnext}" --argjson jstreamSettings "${JstreamSettings}" \
'. += { "tag":"proxy","protocol":"vless","settings":{"vnext":[$jvnext]},"streamSettings":$jstreamSettings}' `

echo "$Jproxy"
exit 0

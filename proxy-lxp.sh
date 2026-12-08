#!/bin/bash

usage() {
    >&2 echo -e "VLESS-XHTTP-PLAIN proxy builder"
    >&2 echo -e "Usage: proxy-lxp <id@domain.com:80:/webpath>[,alpn=h3][,fingerprint=chrome][,mode=packet-up/stream-up/stream-one]"
}

if [ -z "$1" ]; then
    >&2 echo -e "Missing command options.\n"
    usage; exit 1
fi

# id@domain.com:443:/webpath,alpn=h3,fingerprint=chrome,mode=packet-up/stream-up/stream-one
args=(`echo $1 |tr ',' ' '`)
dest="${args[0]}"
for ext_opt in "${args[@]}"
do
    kv=(`echo $ext_opt |tr '=' ' '`)
    case "${kv[0]}" in
        a|alpn)
            ALPN+=("${kv[1]}")
            ;;
        m|mode)
            case "${kv[1]}" in
                pu|packet-up) mode="packet-up" ;;
                su|stream-up) mode="stream-up" ;;
                so|stream-one) mode="stream-one" ;;
            esac
            ;;
        f|fingerprint)
            fingerprint="${kv[1]}"
            ;;
    esac
done# id@domain.com:443:/webpath
options=(`echo $1 |tr '@' ' '`)
id="${options[0]}"
options=(`echo ${options[1]} |tr ':' ' '`)
host="${options[0]}"
port="${options[1]}"
path="${options[2]}"

if [ -z "${id}" ]; then >&2 echo -e "Error: id undefined.\n"; usage; exit 1; fi

if [ -z "${host}" ]; then >&2 echo -e "Error: destination host undefined.\n"; usage; exit 1; fi

if [ -z "${port}" ]; then port=80; fi

if ! [ "${port}" -eq "${port}" ] 2>/dev/null; then >&2 echo -e "Port number must be numeric.\n"; exit 1; fi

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

Jproxy=`jq -nc --arg host "${host}" --argjson jvnext "${Jvnext}" --argjson jstreamSettings "${JstreamSettings}" \
'. += { "tag":"proxy","protocol":"vless","settings":{"vnext":[$jvnext]},"streamSettings":$jstreamSettings}' `

echo "$Jproxy"
exit 0

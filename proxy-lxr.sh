#!/bin/bash

usage() {
    >&2 echo -e "VLESS-XHTTP-REALITY proxy builder"
    >&2 echo -e "Usage: proxy-lxr <id@domain.com:443:/webpath>,<d=yahoo.com>,pub=xxxx[,shortId=abcd][,fingerprint=chrome][,mode=packet-up|stream-up|stream-one][,dl=<dlhost>[:<dlport>]]"
}

if [ -z "$1" ]; then
    >&2 echo -e "Missing command options.\n"
    usage; exit 1
fi

# id@domain.com:443:/webpath,dest=yahoo.com,pub=xxxx,fingerprint=chrome,mode=packet-up,dl=dlhost.com:443
args=(`echo $1 |tr ',' ' '`)
dest="${args[0]}"
for ext_opt in "${args[@]}"
do
    kv=(`echo $ext_opt |tr '=' ' '`)
    case "${kv[0]}" in
        d|dest)
            serverName="${kv[1]}"
            ;;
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
        s|serverName)
            serverName="${kv[1]}"
            ;;
        f|fingerprint)
            fingerprint="${kv[1]}"
            ;;
        pub|publicKey)
            publicKey="${kv[1]}"
            ;;
        shortId)
            shortId="${kv[1]}"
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

if [ -z "${publicKey}" ]; then >&2 echo -e "Error: publicKey undefined.\n"; usage; exit 1; fi

if [ -z "${port}" ]; then port=443; fi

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
JstreamSettings=`jq -nc --arg serverName "${serverName}" --arg publicKey "${publicKey}" --arg shortId "${shortId}" --arg fingerprint "${fingerprint}" --arg path "${path}" \
'. += {"network":"xhttp","security":"reality","realitySettings":{"publicKey":$publicKey,"serverName":$serverName,"shortId":$shortId,"fingerprint":$fingerprint},"xhttpSettings":{"path":$path}}' `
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

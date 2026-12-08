#!/bin/bash

XCONF=/tmp/proxy-xray.json

urlencode() {
    # urlencode <string>
    old_lc_collate=$LC_COLLATE
    LC_COLLATE=C
    local length="${#1}"
    for (( i = 0; i < length; i++ )); do
        local c="${1:$i:1}"
        case $c in
            [a-zA-Z0-9.~_-]) printf '%s' "$c" ;;
            *) printf '%%%02X' "'$c" ;;
        esac
    done
    LC_COLLATE=$old_lc_collate
}

PROTOCOL=`cat $XCONF | jq -r '.outbounds[0].protocol'`
case "${PROTOCOL}" in
    vless)
        XHOST=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].address // empty'`
        XPORT=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].port // empty'`
        WPATH=`cat $XCONF | jq -r '.outbounds[0].streamSettings.wsSettings.path // empty'`
        SPATH=`cat $XCONF | jq -r '.outbounds[0].streamSettings.splithttpSettings.path // empty'`
        SVCNAME=`cat $XCONF | jq -r '.outbounds[0].streamSettings.grpcSettings.serviceName // empty'`
        UUID=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].users[0].id // empty'`
        XENCRYPT=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].users[0].encryption // empty'`
        XSEC=`cat $XCONF | jq -r '.outbounds[0].streamSettings.security // empty'`
        RPBK=`cat $XCONF | jq -r '.outbounds[0].streamSettings.realitySettings.publicKey // empty'`
        RSNI=`cat $XCONF | jq -r '.outbounds[0].streamSettings.realitySettings.serverName // empty'`
        RSID=`cat $XCONF | jq -r '.outbounds[0].streamSettings.realitySettings.shortId // empty'`
        XPATH=`cat $XCONF | jq -r '.outbounds[0].streamSettings.xhttpSettings.path // empty'`
        XMODE=`cat $XCONF | jq -r '.outbounds[0].streamSettings.xhttpSettings.mode // empty'`
        XNETWORK=`cat $XCONF | jq -r '.outbounds[0].streamSettings.network // empty'`
        XFLOW=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].users[0].flow // empty'`
        TSNI=`cat $XCONF | jq -r '.outbounds[0].streamSettings.tlsSettings.serverName // empty'`
        TALPN=`cat $XCONF | jq -r '.outbounds[0].streamSettings.tlsSettings.alpn // empty | join(",")'`
        XFP=`cat $XCONF | jq -r '.outbounds[0].streamSettings | (.tlsSettings.fingerprint // .realitySettings.fingerprint) // empty'`

        XURL="${PROTOCOL}://${UUID}@${XHOST}:${XPORT}?security=${XSEC}&type=${XNETWORK}"
        if [ -n "${XFLOW}" ]; then XURL="${XURL}&flow=${XFLOW}"; fi
        if [ -n "${WPATH}" ]; then XURL="${XURL}&path=$(urlencode ${WPATH})"; fi
        if [ -n "${SPATH}" ]; then XURL="${XURL}&path=$(urlencode ${SPATH})"; fi
        if [ -n "${XPATH}" ]; then XURL="${XURL}&path=$(urlencode ${XPATH})"; fi
        if [ -n "${XMODE}" ]; then XURL="${XURL}&mode=${XMODE}"; fi
        if [ -n "${SVCNAME}" ]; then XURL="${XURL}&serviceName=${SVCNAME}&mode=gun"; fi
        if [ -n "${RPBK}" ]; then XURL="${XURL}&pbk=${RPBK}"; fi
        if [ -n "${RSNI}" ]; then XURL="${XURL}&sni=${RSNI}"; fi
        if [ -n "${RSID}" ]; then XURL="${XURL}&sid=${RSID}"; fi
        if [ -n "${TSNI}" ]; then XURL="${XURL}&sni=${TSNI}"; fi
        if [ -n "${TALPN}" ]; then XURL="${XURL}&alpn=$(urlencode ${TALPN})"; fi
        if [ -n "${XFP}" ]; then XURL="${XURL}&fp=${XFP}"; fi
        XURL="${XURL}#${XHOST}:${XPORT}"
        ;;
    vmess)
        XHOST=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].address'`
        XPORT=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].port'`
        WPATH=`cat $XCONF | jq -r '.outbounds[0].streamSettings.wsSettings.path'`
        UUID=`cat $XCONF | jq -r '.outbounds[0].settings.vnext[0].users[0].id'`
        XNETWORK=`cat $XCONF | jq -r '.outbounds[0].streamSettings.network'`
        JXURL=`echo '{}' |jq --arg xhost "${XHOST}" --arg xport "${XPORT}" '. += {"v":2,"add":$xhost,"port":$xport}' `
        JXURL=`echo ${JXURL} | jq --arg uuid "${UUID}" --arg network "${XNETWORK}" '. += {"id":$uuid,"net":$network}' `
        JXURL=`echo ${JXURL} | jq '. += {"scy":"auto","tls":"tls"}' `
        if [ "${WPATH}" != "null" ]; then
            JXURL=`echo ${JXURL} | jq --arg wpath "${WPATH}" '. += {"path":$wpath}' `
        fi
        JXURL=`echo ${JXURL} |jq --arg xhost "${XHOST}" --arg xport "${XPORT}" '. += {"ps":($xhost+":"+$xport)}' `
        XURL=`echo $JXURL|jq -c|base64|tr -d '\n'`
        XURL="${PROTOCOL}://${XURL}"
        ;;
    trojan)
        XHOST=`cat $XCONF | jq -r '.outbounds[0].settings.servers[0].address'`
        XPORT=`cat $XCONF | jq -r '.outbounds[0].settings.servers[0].port'`
        XPASS=`cat $XCONF | jq -r '.outbounds[0].settings.servers[0].password'`
        WPATH=`cat $XCONF | jq -r '.outbounds[0].streamSettings.wsSettings.path'`
        XURL="${PROTOCOL}://${XPASS}@${XHOST}:${XPORT}"
        if [ "${WPATH}" != "null" ]; then
            XURL="${XURL}/?type=ws&path=$(urlencode ${WPATH})"
        fi
        XURL="${XURL}#${XHOST}:${XPORT}"
        ;;
    *)
        echo "Unknown protocol: ${PROTOCOL}"
        echo "Abort"
        exit 2
        ;;
esac

#echo "VPS-Server: ${XHOST}"
echo "Xray-URL: ${XURL}"
qrencode -m 2 -t ANSIUTF8 "${XURL}"
exit 0




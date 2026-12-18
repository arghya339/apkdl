#!/bin/bash

# Copyright (C) 2025, Arghyadeep Mondal <github.com/arghya339>

CONTENT_TYPE="application/octet-stream"  # octet-stream = binary data being sent
ACCEPT_LANGUAGE="en-US,en;q=0.9"  # client language prefers US-English with 90% quality rating
CONNECTION="keep-alive"  # requests to keep TCP connection open for multiple requests
UPGRADE_INSECURE_REQUESTS="1"  # client prefers HTTPS connections over HTTP
CACHE_CONTROL="max-age=0"  # tells intermediaries not to use cached versions, forces fresh request
ACCEPT="text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,image/apng,*/*;q=0.8"  # Accept header: Specifies what content types the client can handle, with quality preferences
ALL_HEADER=(
  --header="User-Agent: $USER_AGENT"
  --header="Content-Type: $CONTENT_TYPE"
  --header="Accept-Language: $ACCEPT_LANGUAGE"
  --header="Connection: $CONNECTION"
  --header="Upgrade-Insecure-Requests: $UPGRADE_INSECURE_REQUESTS"
  --header="Cache-Control: $CACHE_CONTROL"
  --header="Accept: $ACCEPT"
)

APKPureSearch() {
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  app_name=$(echo "$appName" | tr '[:upper:]' '[:lower:]' | sed 's/ /+/g')

  if [ -n "$app_name" ]; then
    apiUrl="https://apkpure.com/api/v1/search_suggestion_new?key=${app_name}&limit=20"
    aria2c -q -o response.json "${ALL_HEADER[@]}" --connect-timeout=30 --save-cookies=cookies.txt --check-certificate=false --referer="https://apkpure.com" --async-dns=true --async-dns-server="$cloudflareIP" "$apiUrl"
    responseJSON=$(cat response.json) && rm -f response.json

    index=0
    while IFS= read -r line; do
      if [ -n "$line" ]; then
        decoded=$(echo "$line" | base64 --decode)
        title=$(echo "$decoded" | jq -r '.title')
        package=$(echo "$decoded" | jq -r '.packageName')
        url=$(echo "$decoded" | jq -r '.fullUrl')

        titles[$index]="$title"
        packages[$index]="$package"
        urls[$index]="$url"
        ((index++))
      fi
    done < <(jq -r '.[] | select(.packageName != null) | @base64' <<< "$responseJSON")

    if [ ${#titles[@]} -gt 0 ]; then
      buttons=("<Select>" "<Back>")
      if menu titles buttons; then
        appName=${titles[selected_option_idx]}
        pkgName=${packages[selected_option_idx]}
        appLink=${urls[selected_option_idx]}
        echo -e "$info appName: $appName"
        echo -e "$info pkgName: $pkgName"
        echo -e "$info appLink: ${Blue}$appLink${Reset}"
        return
      else
        return 1
      fi
    else
      searchUrl="https://apkpure.com/search?q=$app_name"
      aria2c -q -o apkpure_page.html -d "$HOME" "${ALL_HEADER[@]}" --connect-timeout=30 --load-cookies=cookies.txt --save-cookies=cookies.txt --check-certificate=false --referer="https://apkpure.com/" --async-dns=true --async-dns-server="$cloudflareIP" "$searchUrl" && searchHTML=$(cat "$HOME/apkpure_page.html") && rm -f ~/apkpure_page.html
      while IFS=, read -r appLink appName by; do
        appLinks+=("$appLink")
        appNames+=("$appName")
        bys+=("$by")
      done < <(pup 'ul.search-res li a.dd json{}' <<< "$searchHTML" | jq -r '.[] | "\(.href),\(.children[1].children[0].text),\(.children[1].children[1].text)"')
      for i in "${!appNames[@]}"; do
        results+=("${appNames[i]} by ${bys[i]}")
      done
      buttons=("<Select>" "<Back>")
      if menu results buttons; then
        appName="${appNames[selected_option_idx]}"
        by="${bys[selected_option_idx]}"
        appLink="${appLinks[selected_option_idx]}"
        echo -e "$info Selected App: $appName by $by"
        echo -e "$info appLink: ${Blue}$appLink${Reset}"
        return
      else
        return 1
      fi
    fi
  else
    return 1
  fi
}

AllVersions() {
  AllVersions="$appLink/versions"
  aria2c -q -o apkpure_page.html -d "$HOME" "${ALL_HEADER[@]}" --connect-timeout=30 --save-cookies=cookies.txt --load-cookies=cookies.txt --check-certificate=false --referer="$appLink" --async-dns=true --async-dns-server="$cloudflareIP" "$AllVersions" && allVersionsHTML=$(cat "$HOME/apkpure_page.html") && rm -f ~/apkpure_page.html
  allVersionsJSON=$(pup 'ul.ver-wrap li json{}' <<< "$allVersionsHTML")

  json_data=$(jq -r '
  [
    .[]
    | .children[]?
    | select(.class? | contains("ver_download_link"))
    | {
        versionName: (
          [.. | select(.class? == "ver-item-n dt-version-name-link")? | .text][0]
          | sub("\\n\\s+"; " ") | gsub("\\s+"; " ") | sub("^\\s+"; "")
        ),
        fileSize: [.. | select(.class? == "ver-item-s")? | .text][0],
        updateOn: [.. | select(.class? | contains("update-on"))? | .text][0],
        variant: .["data-dt-variant"],
        versionLink: [.. | select(.tag? == "a" and .href?)? | .href][0]
      }
  ]' <<< "$allVersionsJSON")

  readarray -t versionNames < <(jq -r '.[].versionName' <<< "$json_data")
  readarray -t fileSizes < <(jq -r '.[].fileSize' <<< "$json_data")
  readarray -t updateOns < <(jq -r '.[].updateOn' <<< "$json_data")
  readarray -t variants < <(jq -r '.[].variant' <<< "$json_data")
  readarray -t versionLinks < <(jq -r '.[].versionLink' <<< "$json_data")

  versions=()
  for i in "${!versionNames[@]}"; do
    versions+=("${versionNames[$i]} | ${fileSizes[$i]} | ${updateOns[$i]}")
  done

  buttons=("<Select>" "<Back>")
  if menu versions buttons; then
    versionName="${versionNames[selected_option_idx]}"
    fileSize="${fileSizes[selected_option_idx]}"
    updateOn="${updateOns[selected_option_idx]}"
    variant="${variants[selected_option_idx]}"
    versionLink="${versionLinks[selected_option_idx]}"
    echo -e "$info versionName: $versionName"
    echo -e "$info fileSize: $fileSize"
    echo -e "$info updateOn: $updateOn"
    echo -e "$info variant: $variant"
    echo -e "$info versionLink: ${Blue}$versionLink${Reset}"
    return
  else
    return 1
  fi
}

APKPureVariant() {
  aria2c -q -o apkpure_page.html -d "$HOME" "${ALL_HEADER[@]}" --connect-timeout=30 --save-cookies=cookies.txt --load-cookies=cookies.txt --check-certificate=false --referer="$AllVersions" --async-dns=true --async-dns-server="$cloudflareIP" "$versionLink" && versionHTML=$(cat "$HOME/apkpure_page.html") && rm -f ~/apkpure_page.html
  downloads=$(pup 'ul.dev-partnership-head-info li div.head text{}' <<< "$versionHTML" | sed -n '2p')
  languages=$(pup 'div.fancybox-custom-dialog-2#language-dialog ul li text{}' <<< "$versionHTML")
  permissions=$(pup 'div.fancybox-custom-dialog-2#permission-dialog ul li text{}' <<< "$versionHTML")

  variantsJSON=$(pup 'div.apk json{}' <<< "$versionHTML")
  index=0
  while IFS= read -r line; do
    version[$index]=$(echo "$line" | jq -r '.children[1].children[0].children[0].text')
    versionCode[$index]=$(echo "$line" | jq -r '.children[1].children[0].children[1].text' | tr -d '()')
    TYPE[$index]=$(echo "$line" | jq -r '.children[1].children[0].children[2].text')
    updateOn[$index]=$(echo "$line" | jq -r '.children[1].children[1].children[0].text')
    fileSize[$index]=$(echo "$line" | jq -r '.children[1].children[1].children[1].text')
    minAndroid[$index]=$(echo "$line" | jq -r '.children[1].children[1].children[2].text')
    dlLink[$index]=$(echo "$line" | jq -r '.children[2].href')
    versionTitle[$index]=$(echo "$line" | jq -r '.children[3].children[0].children[0].text')
    architecture[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[0].children[1].text')
    requiresAndroid[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[1].children[1].text')
    signatures[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[2].children[1].text')
    screenDPI[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[3].children[1].text')
    fileSHA1[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[4].children[1].text')
    xFileSHA1[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[6].children[1].text')
    uploadedBy[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[5].children[1].text')
    xUploadedBy[$index]=$(echo "$line" | jq -r '.children[3].children[1].children[0].children[7].children[1].text')
    #type[$index]=$(echo "$line" | jq -r '.class')
    pkgName[$index]=$(echo "$line" | jq -r '.["data-dt-app"]')
    ((index++))
  done < <(jq -c '.[]' <<< "$variantsJSON")

  variants=()
  for ((i=0; i<index; i++)); do
    variants+=("${versionCode[$i]} | ${architecture[$i]} | ${minAndroid[$i]} | ${TYPE[$i]} | ${screenDPI[$i]}") # ${fileSize[$i]} | ${updateDate[$i]}")
  done

  if [ "$variant" == "true" ]; then
    buttons=("<Select>" "<Back>")
    menu variants buttons || return 1
  elif [ "$variant" == "false" ]; then
    selected_option_idx=0
  fi
  if [[ "$selected_option_idx" =~ ^[0-9]+$ ]]; then
    version="${version[selected_option_idx]}"
    versionCode="${versionCode[selected_option_idx]}"
    TYPE="${TYPE[selected_option_idx]}"
    updateOn="${updateOn[selected_option_idx]}"
    fileSize="${fileSize[selected_option_idx]}"
    dlLink=$(html2text <<< "${dlLink[selected_option_idx]}")
    arch="${architecture[selected_option_idx]}"
    requiresAndroid="${requiresAndroid[selected_option_idx]}"
    signatures="${signatures[selected_option_idx]}"
    screenDPI="${screenDPI[selected_option_idx]}"
    [ "${TYPE}" == "APK" ] && fileSHA1="${fileSHA1[selected_option_idx]}" || baseAPK="${fileSHA1[selected_option_idx]}"
    [ "${TYPE}" == "APK" ] && uploadedBy="${uploadedBy[selected_option_idx]}" || splitAPK="${uploadedBy[selected_option_idx]}"
    pkgName="${pkgName[selected_option_idx]}"
    baseAPK="${baseAPK[selected_option_idx]}"
    [ "$TYPE" == "APK" ] && file_ext=".apk" || file_ext=".apks"

    echo -e "$info version               : $version"
    echo -e "$info versionCode           : $versionCode"
    echo -e "$info TYPE                  : $TYPE"
    echo -e "$info updateON              : $updateOn"
    echo -e "$info fileSize              : $fileSize"
    echo -e "$info dlLink                : ${Blue}$dlLink${Reset}"
    echo -e "$info supportedarchitecture : $arch"
    echo -e "$info requiresAndroid       : $requiresAndroid"
    echo -e "$info signatures            : $signatures"
    echo -e "$info screenDPI             : $screenDPI"
    [ "${TYPE}" == "XAPK" ] && fileSHA1="$xFileSHA1"
    echo -e "$info fileSHA1              : $fileSHA1"
    [ "$baseAPK" != "" ] && echo -e "$info baseAPK               : $baseAPK"
    [ "$splitAPK" != "" ] && echo -e "$info splitAPK              : $splitAPK"
    [ "${TYPE}" == "APK" ] && echo -e "$info uploadedBy            : $uploadedBy"
    [ "${TYPE}" == "XAPK" ] && echo -e "$info uploadedBy            : $xUploadedBy"
    echo -e "$info pkgName               : $pkgName"
    echo -e "$info Downloads             : $downloads"
    #echo -e "$info Languages             : $languages"
    #echo -e "$info Permissions           : $permissions"
    return
  else
    return 1
  fi
}

dlAPKPure() {
  while true; do
    if [ $isMacOS == true ]; then
      aria2c  -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" "${ALL_HEADER[@]}" --connect-timeout=30 --save-cookies=cookies.txt --load-cookies=cookies.txt --check-certificate=false --referer="$versionLink" --ca-certificate="/etc/ssl/cert.pem" --async-dns=true  --async-dns-server="$cloudflareIP" "$dlLink"
      exitStatus=$?
    else
      aria2c  -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" "${ALL_HEADER[@]}" --connect-timeout=30 --save-cookies=cookies.txt --load-cookies=cookies.txt --check-certificate=false --referer="$versionLink" --async-dns=true  --async-dns-server="$cloudflareIP" "$dlLink"
      exitStatus=$?
    fi
    echo
    [ $exitStatus -eq 0 ] && { rm -f cookies.txt; break; } || sleep 5
  done

  if [ $isMacOS == true ]; then
    sha1sum=$(shasum -a 1 "$apkPath" | cut -d' ' -f1)
  else
    sha1sum=$(sha1sum "$apkPath" | cut -d' ' -f1)
  fi
  if [ "$fileSHA1" == "$sha1sum" ]; then
    echo -e "$good Downloaded file appears in the original state.\n"
  else
    echo -e "$notice Look like downloaded file appears corrupted!"
    echo -e "$notice SHA1 SUM Diffs - Expected: ${Cyan}$fileSHA1${Reset} ~ Result: ${Cyan}$sha1sum${Reset}"
  fi
}
###########################################################################################################

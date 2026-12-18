#!/bin/bash

# Copyright (C) 2025, Arghyadeep Mondal <github.com/arghya339>

<<comment
ApiKey: ~/RE/Uptodown_v7.46/sources/com/uptodown/util/NativeApiKey.java.getAuthApikey() -> C++ native shared library (~/RE/Uptodown_v7.46/resources/lib/arm64-v8a/libuptodown-native.so)

strings ~/RE/Uptodown_v7.46/resources/lib/arm64-v8a/libuptodown-native.so | grep Java  # (Java_<package_name>_<class_name>_<method_name>)

objdump -d ~/RE/Uptodown_v7.46/resources/lib/arm64-v8a/libuptodown-native.so  # <Java_com_uptodown_util_NativeApiKey_getAuthApikey>: adr(offset) - 0x600 (Encrypted ciphertext length: 44 bytes) and 0x62c (Decryption algorithm is XOR length: 4 bytes)

bash -c '
soFile="$HOME/RE/Uptodown_v7.46/resources/lib/arm64-v8a/libuptodown-native.so"
c_bytes=($(dd if="$soFile" bs=1 skip=1536 count=44 2>/dev/null | od -An -tu1))
k_bytes=($(dd if="$soFile" bs=1 skip=1580 count=4 2>/dev/null | od -An -tu1))
for i in "${!c_bytes[@]}"; do
  c="${c_bytes[i]}"; k="${k_bytes[$((i % 4))]}"
  val=$((c ^ k))
  out+=$(printf "\\x$(printf "%02x" $val)")
done
echo "Decrypted Secret Key: $out"
'
comment

#source <(curl -sL https://raw.githubusercontent.com/arghya339/Simplify/refs/heads/next/bash/menu.sh); read rows cols < <(stty size); bButtons=("<Select>" "<Back>"); isAndroid=false

secretKey="MDGMXUMdvHJBG/vjdFgmqX6LUdy7ecfwvYNd0gyfOCs="  # Extracted Native API secret key from libuptodown-native.so
unixTime=$(date +%s)  # Current Unix timestamp
hmac=$(printf "%s" "$unixTime" | openssl dgst -sha256 -hmac "$secretKey" | awk '{print $2}')  # Compute HMAC-SHA256 signature using openssl

if [ $isAndroid == true ]; then
  majorAndroidVersion=$(getprop ro.build.version.release | cut -d. -f1)
  deviceManufacturer=$(getprop ro.product.manufacturer)
  deviceModel=$(getprop ro.product.model)
  buildId=$(getprop ro.build.id)
elif [ -n "$serial" ]; then
  #androidId=$(adb -s $serial shell settings get secure android_id)  # ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6470o()#L938
  majorAndroidVersion=$(adb -s $serial shell "getprop ro.build.version.release" | cut -d. -f1)
  deviceManufacturer=$(adb -s $serial shell "getprop ro.product.manufacturer")
  deviceModel=$(adb -s $serial shell "getprop ro.product.model")
  buildId=$(adb -s $serial shell "getprop ro.build.id")
else
  deviceInfoJson=$(curl -sL "https://raw.githubusercontent.com/arghya339/apkdl/refs/heads/main/deviceInfo.json")
  majorAndroidVersion=$(jq -r '.Build.VERSION.RELEASE' <<< "$deviceInfoJson" | cut -d. -f1)
  deviceManufacturer=$(jq -r '.Build.MANUFACTURER' <<< "$deviceInfoJson")
  deviceModel=$(jq -r '.Build.MODEL' <<< "$deviceInfoJson")
  buildId=$(jq -r '.Build.ID' <<< "$deviceInfoJson")
fi

[ -z "$androidId" ] && androidId="3cbace72206a6d25"  # Extracted from Genymotion Emulator as other real android_id not work for u2dFetchVersionsByAppId() and u2dCheckBatchAppUpdates()
userAgent="Dalvik/2.1.0 (Linux; U; Android $majorAndroidVersion; $deviceModel Build/$buildId)"
u2dVersion="7.46"; clientVersion=$(tr -d '.' <<< "$u2dVersion")  # https://uptodown-android.en.uptodown.com/android

# Auth: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6462f()#L755
u2dAuth() {
  u2dAuthJson=$(curl -sLX POST "https://api.uptodown.app:443/auth/token?identifier=${androidId}" -H "Client-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Content-Type: application/x-www-form-urlencoded" -d "clientID=8&unixtime=${unixTime}&hmac=${hmac}&id_plataforma=13&lang=en&identifier=${androidId}")
  u2dAuthToken=$(jq -r '.token' <<< "$u2dAuthJson")
  jq -e 'has("token")' <<< "$u2dAuthJson" &>/dev/null && return || { echo -e "$bad Uptodown auth failed !!"; return 1; }
}

# Search: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6453L()#L514
u2dSearch() {
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && { appName=; return 1; }; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  echo -e "$running Searching for $appName..."
  app_name=$(sed 's/ /+/g' <<< "$appName"); result_per_page="30"; result_start_idx="0"
  while true; do
    hasSearchFailed=false
    searchJson=$(curl -sL "https://api.uptodown.app/v1/app/search?query=${app_name}&page%5Blimit%5D=${result_per_page}&page%5Boffset%5D=${result_start_idx}&id_plataforma=13&lang=en" -H "Client-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
    jq -e 'has("items")' <<< "$searchJson" &>/dev/null || hasSearchFailed=true

    if [ "$hasSearchFailed" = true ]; then
      [ "$result_start_idx" -eq 0 ] && { echo -e "$notice Uptodown search failed for $appName!!"; return 1; } || { echo -e "$notice No more results, you reached the end!!"; result_start_idx=$((result_start_idx - result_per_page)); continue; }
    fi
    totalApps=$(jq '.items | length' <<< "$searchJson")
    if [ "$totalApps" -eq 0 ]; then
      [ "$result_start_idx" -eq 0 ] && { echo -e "$notice No results found for $appName."; return 1; } || { echo -e "$notice No more results, you reached the end!!"; result_start_idx=$((result_start_idx - result_per_page)); continue; }
    fi
    ids=($(jq -r '.items[].id' <<< "$searchJson"))
    mapfile -t names < <(jq -r '.items[].name' <<< "$searchJson")
    mapfile -t authorNames < <(jq -r '.items[].authorName' <<< "$searchJson")
    mapfile -t descriptions < <(jq -r '.items[].description' <<< "$searchJson")
    packagenames=($(jq -r '.items[].packagename' <<< "$searchJson"))
    #iconURLs=($(jq -r '.items[].iconURL' <<< "$searchJson"))
    [ $result_start_idx -ne 0 ] && names+=(Prev)
    names+=(Next)
    menu names bButtons descriptions || return 1
    if [ "${names[selected_option_idx]}" == "Prev" ]; then
      result_start_idx=$(((result_start_idx - result_per_page))); continue
    elif [ "${names[selected_option_idx]}" == "Next" ]; then
      result_start_idx=$(((result_start_idx + result_per_page))); continue
    else
      echo "selected: ${names[selected_option_idx]}"
      appId="${ids[selected_option_idx]}"; packagename="${packagenames[selected_option_idx]}"
      return
    fi
  done
}

# FetchAppIdByPkg: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6463g()#L775
u2dFetchAppIdByPkg() {
  while true; do read -r -p ">> Enter pkgName: " pkgName; [[ "$pkgName" =~ ^[Qq] ]] && { pkgName=; return 1; }; [ -n "$pkgName" ] && break || echo -e "$notice Please enter a valid package name !!"; done
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  appIdByPkgJson=$(curl -sL "https://www.uptodown.app/eapi/apps/byPackagename/${pkgName}?id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  [ $(jq -r '.success' <<< "$appIdByPkgJson") -eq 1 ] && { appId=$(jq -r '.data.appID' <<< "$appIdByPkgJson"); echo -e "$info appID: $appId"; return; } || { echo -e "$notice Failed to fetch appID for $pkgName !!"; return 1; }
}

# FetchAppInfoById: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6473t()#L1193
u2dFetchAppInfoById() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  appInfoJson=$(curl -sL "https://www.uptodown.app/eapi/v3/apps/${1}/device/${androidId}?id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  if [ $(jq -r '.success' <<< "$appInfoJson") -eq 1 ]; then
    appId=$(jq -r '.data.appID' <<< "$appInfoJson"); echo "appID: $appId"
    echo "appName: $(jq -r '.data.name' <<< "$appInfoJson")"
    #icon=$(jq -r '.data.icon' <<< "$appInfoJson")
    echo "by: $(jq -r '.data.author' <<< "$appInfoJson")"
    #jq -r '.data.lastVersionCode' <<< "$appInfoJson"
    echo "lastUpdate: $(jq -r '.data.lastUpdate' <<< "$appInfoJson")"
    #jq -r '.data.size' <<< "$appInfoJson"
    #jq -r '.data.minSDK' <<< "$appInfoJson"
    rating=$(jq -r '.data.rating' <<< "$appInfoJson")
    [ ${#rating} -eq 2 ] && rating="${rating:0:1}.${rating:1}"
    echo "rating: $rating"
    #jq -r '.data.weeklyDownloads' <<< "$appInfoJson"
    echo "totalRating: $(jq -r '.data.ratingCount' <<< "$appInfoJson")"
    echo "totalAppPermissions: $(jq -r '.data.permissionCount' <<< "$appInfoJson")"
    #jq -r '.data.organizationID' <<< "$appInfoJson"
    newFeatures=$(jq -r '.data.newFeatures' <<< "$appInfoJson"); [ -n "$newFeatures" ] && echo "newFeatures: $newFeatures"
    md5Sign=$(jq -r '.data.md5Signature' <<< "$appInfoJson"); echo "appMd5Sign: $md5Sign"
    #echo "description: $(jq -r '.data.description' <<< "$appInfoJson" | html2text)"
    echo "shortDesc: $(jq -r '.data.shortDescription' <<< "$appInfoJson")"
    #jq -r '.data.sha256' <<< "$appInfoJson"
    echo "website: $(jq -r '.data.website' <<< "$appInfoJson")"
    echo "packagename: $(jq -r '.data.packagename' <<< "$appInfoJson")"
    #jq -r '.data.containAds' <<< "$appInfoJson"
    #jq -r '.data.openSource' <<< "$appInfoJson"
    #jq -r '.data.email' <<< "$appInfoJson"
    #jq -r '.data.privacyPolicyURL' <<< "$appInfoJson"
    apkUrl=$(jq -r '.data.compatibleFile.apkURL' <<< "$appInfoJson"); echo "apkURL: $apkUrl"
    sha256Sum=$(jq -r '.data.compatibleFile.sha256' <<< "$appInfoJson"); echo "apkSha256Sum: $sha256Sum"
    #jq -r '.data.compatibleFile.minSDK' <<< "$appInfoJson"
    abis=$(jq -r '.data.compatibleFile.abis[]' <<< "$appInfoJson"); echo "compatibleAbis: $abis"
    fileId=$(jq -r '.data.compatibleFile.fileID' <<< "$appInfoJson"); echo "fileID: $fileId"
    version=$(jq -r '.data.compatibleFile.version' <<< "$appInfoJson"); echo "version: $version"
    versionCode=$(jq -r '.data.compatibleFile.versionCode' <<< "$appInfoJson"); echo "versionCode: $versionCode"
    size=$(jq -r '.data.compatibleFile.size' <<< "$appInfoJson"); echo "dlSize: $size"
    densities=$(jq -r '.data.compatibleFile.densities[]' <<< "$appInfoJson"); echo "compatibleDensities: $densities"
    #jq -r '.data.compatibleFile.requiredFeatures[]' <<< "$appInfoJson"
    fileType=$(jq -r '.data.compatibleFile.fileType' <<< "$appInfoJson"); echo "fileType: $fileType"
    echo "gplayURL: $(jq -r '.data.compatibleFile.gplayURL' <<< "$appInfoJson")"
    launcherName=$(jq -r '.data.compatibleFile.apkName' <<< "$appInfoJson"); echo "AppLauncerName: $launcherName"
    echo "Downloads: $(jq -r '.data.downloads' <<< "$appInfoJson")"
    #jq -r '.data.categoryData.name' <<< "$appInfoJson"
    echo "isGame: $(jq -r '.data.categoryData.isGame' <<< "$appInfoJson")"
    echo "appURL: $(jq -r '.data.urlShare' <<< "$appInfoJson")"
    #jq -r '.data.license' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.licenseName' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.licenseFileURL' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.sourceCodeLink' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.distributionModelName' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.subscription' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.containAds' <<< "$appInfoJson"
    #jq -r '.data.distributionDetail.copyright' <<< "$appInfoJson"
    #jq -r '.data.versionRequired' <<< "$appInfoJson"
    #jq -r '.data.organizationName' <<< "$appInfoJson"
    #jq -r '.data.totalVersions' <<< "$appInfoJson"
    #jq -r '.data.versionID' <<< "$appInfoJson"
    #jq -r '.data.ranking.text' <<< "$appInfoJson"
  else
    echo -e "$notice Failed to fetch app info for $1 !!"; return 1
  fi
}

# FetchDlUrl: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6478y()#L1274
u2dFetchDlUrl() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  dlJson=$(curl -sL "https://api.uptodown.app/v2/app/${1}/file/${2}?update=${3:-0}&resumeDownload=0&id_plataforma=13&lang=en" -H "Client-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  if jq -e 'has("downloadURL")' <<< "$dlJson" &>/dev/null; then
    apkUrl=$(jq -r '.downloadURL' <<< "$dlJson")
    filename=$(jq -r '.filename' <<< "$dlJson")
    #authorName=$(jq -r '.authorName' <<< "$dlJson")
    size=$(jq -r '.size' <<< "$dlJson")
    #version=$(jq -r '.version' <<< "$dlJson")
    sha256=$(jq -r '.sha256' <<< "$dlJson")
    echo "apkURL: $apkUrl"
    return
  else
    echo -e "$notice Failed to fetch direct download URL from Uptodown !!"; return 1
  fi
}

# FetchVersionsByAppId: ~/RE/Uptodown_v7.46/sources/p000/C3850j9.java.invokeSuspend()#L900
u2dFetchVersionsByAppId() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  result_per_page="30"; result_start_idx="0"
  while true; do
    hasVersionsFetchFailed=false
    versionsJson=$(curl -sL "https://www.uptodown.app/eapi/v3/app/${1}/device/${androidId}/compatible/versions?page%5Blimit%5D=${result_per_page}&page%5Boffset%5D=${result_start_idx}&id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
    (jq -e 'has("success")' <<< "$versionsJson" &>/dev/null && [ $(jq -r '.success' <<< "$versionsJson") -eq 1 ]) || hasVersionsFetchFailed=true
    if [ $hasVersionsFetchFailed == true ]; then
      [ $result_start_idx -eq 0 ] && { echo -e "$notice Failed to fetch compatible versions for $1 !!"; return 1; } || { echo -e "$notice No more results, you reached the end!!"; result_start_idx=$((result_start_idx - result_per_page)); continue; }
    fi
    totalVersions=$(jq '.data | length' <<< "$versionsJson")
    if [ $totalVersions -eq 0 ]; then
      [ "$result_start_idx" -eq 0 ] && { echo -e "$notice No compatible versions found for $1 !!"; return 1; } || { echo -e "$notice No more results, you reached the end!!"; result_start_idx=$((result_start_idx - result_per_page)); continue; }
    fi
    fileIds=($(jq -r '.data[].fileID' <<< "$versionsJson"))
    mapfile -t versions < <(jq -r '.data[].version' <<< "$versionsJson")
    sizesInBytes=($(jq -r '.data[].sizeInBytes' <<< "$versionsJson"))
    mapfile -t sizes < <(jq -r '.data[].size' <<< "$versionsJson")
    mapfile -t lastUpdates < <(jq -r '.data[].lastUpdate' <<< "$versionsJson")
    mapfile -t minSDKVersions < <(jq -r '.data[].minSDKVersion' <<< "$versionsJson")
    abis=($(jq -r '.data[].abi' <<< "$versionsJson"))
    mapfile -t abiss < <(jq -r '.data[].abis[]' <<< "$versionsJson")
    mapfile -t densities < <(jq -r '.data[].densities' <<< "$versionsJson")
    versionCodes=($(jq -r '.data[].versionCode' <<< "$versionsJson"))
    sha256s=($(jq -r '.data[].sha256' <<< "$versionsJson"))
    sdkVersions=($(jq -r '.data[].sdkVersion' <<< "$versionsJson"))
    mapfile -t requiredFeaturess < <(jq -r '.data[].requiredFeatures[]' <<< "$versionsJson")
    fileTypes=($(jq -r '.data[].fileType' <<< "$versionsJson"))
    versionsList=()
    for ((i=0; i<$totalVersions; i++)); do
      versionsList+=("${versions[i]} (${versionCodes[i]}) | ${abis[i]} | ${minSDKVersion[i]} | ${densities[i]} | ${fileTypes[i]} | ${sizes[i]} | ${lastUpdates[i]}")
    done
    [ $result_start_idx -ne 0 ] && versionsList+=(Prev)
    versionsList+=(Next)
    menu versionsList bButtons fileIds || return 1
    if [ "${versionsList[selected_option_idx]}" == "Prev" ]; then
      result_start_idx=$(((result_start_idx - result_per_page))); continue
    elif [ "${versionsList[selected_option_idx]}" == "Next" ]; then
      result_start_idx=$(((result_start_idx + result_per_page))); continue
    else
      echo "selected: ${versions[selected_option_idx]} (${versionCodes[selected_option_idx]})"
      fileId="${fileIds[selected_option_idx]}"
      sha256="${sha256s[selected_option_idx]}"
      fileType="${fileTypes[selected_option_idx]}"
      return
    fi
  done
}

# FetchFilePermissions: ~/RE/Uptodown_v7.46/sources/p000/tr1.java.invokeSuspend()#L105
u2dViewAppPermissions() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  permissionsJson=$(curl -sL "https://api.uptodown.app/v1/file/${1}/permissions?id_plataforma=13&lang=en" -H "Client-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  jq -e 'has("stats")' <<< "$permissionsJson" &>/dev/null && { declared=$(jq -r '.stats.declared' <<< "$permissionsJson"); permissions=$(jq -r '.permissions' <<< "$permissionsJson"); } || { echo -e "$notice Failed to fetch app permissions for $1 !!"; return 1; }
}
#u2dViewAppPermissions "1244826999" && echo "$declared permissions declared."

# VirusTotalSafetyReport: ~/RE/Uptodown_v7.46/sources/p000/a60.java.invokeSuspend()
u2dVirusTotalReport() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  [[ "$1" =~ ^[0-9]+$ ]] && reportReqUrl="https://api.uptodown.app/v1/file/${1}/virus-report?id_plataforma=13&lang=en" || reportReqUrl="https://api.uptodown.app/v1/file/sha256/${1}/virus-report?id_plataforma=13&lang=en"
  vtJson=$(curl -sL "$reportReqUrl" -H "Client-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  jq -e 'has("vtReportLink")' <<< "$vtJson" &>/dev/null || { echo -e "$notice Failed to fetch vt report from Uptodown !!"; return 1; }
  vtReportLink=$(jq -r '.vtReportLink' <<< "$vtJson"); echo "vtReportLink: $vtReportLink"; return
}
#u2dVirusTotalReport "1244826999" #/ "d7e7cf9aaf085ba41ec66a14ee6722c7ce9219476fbb5500df6f45e4d3667262"

# FetchFilePermissions: ~/RE/Uptodown_v7.46/sources/p000/tr1.java.invokeSuspend()#L84
u2dListAppLanguages() {
  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }
  languagesJson=$(curl -s "https://www.uptodown.app/eapi/v2/app/${1}/languages?id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  [ $(jq -r '.success' <<< "$languagesJson") -eq 1 ] && { languages=$(jq -r '.data[]' <<< "$languagesJson"); return; } || { echo -e "$notice Failed to fetch list of app languages for $1 !!"; return 1; }
}
#u2dListAppLanguages "16786" && echo "supported app languages: $languages"

# SyncAppsInfo: ~/RE/Uptodown_v7.46/sources/p000/fh3.java.m6452K()#L358
u2dSyncInstalledApps() {
  local -n appsName=$1
  local -n appsPkg=$2
  local -n appsVCode=$3
  local -n appsVName=$4
  local -n isSystemApps=$5
  local -n apksSha256Sum=$6
  local -n appsMd5Sign=$7
  local -n appsMinSdk=$8

  [ ${#appsPkg[@]} -eq 0 ] && return 1

  [ -z $u2dAuthToken ] && { u2dAuth || return 1; }

  appsJson="[{\"name\":\"${appsName[0]}\",\"packagename\":\"${appsPkg[0]}\",\"versionCode\":${appsVCode[0]},\"versionName\":\"${appsVName[0]}\",\"isSystemApp\":${isSystemApps[0]},\"sha256Base\":\"${apksSha256Sum[0]}\",\"md5Signature\":\"${appsMd5Sign[0]}\",\"minSDKVersion\":${appsMinSdk[0]}}"
  for ((i=1; i<${#appsPkg[@]}; i++)); do
    appsJson+=",{\"name\":\"${appsName[i]}\",\"packagename\":\"${appsPkg[i]}\",\"versionCode\":${appsVCode[i]},\"versionName\":\"${appsVName[i]}\",\"isSystemApp\":${isSystemApps[i]},\"sha256Base\":\"${apksSha256Sum[i]}\",\"md5Signature\":\"${appsMd5Sign[i]}\",\"minSDKVersion\":${appsMinSdk[i]}}"
  done
  appsJson+=']'

  jq -n --arg identifier "$androidId" --arg app_version "$clientVersion" --arg apps "$appsJson" '{identifier: $identifier, app_version: $app_version, apps: $apps}' | gzip -c > /tmp/zipped.bin

  trackerSaveJson=$(curl -sL "https://t.uptodown.app/eapi/v3/tracker/apps/save?identifier=${androidId}&id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}" -F "lang=en" \
    -F "zipped=@/tmp/zipped.bin;type=application/octet-stream;filename=zipped" | (printf "\x1f\x8b\x08\x00\x00\x00\x00\x00\x00\x03" && cat) | gzip -dc 2>/dev/null)
  (jq -e 'has("success")' <<< "$trackerSaveJson" &>/dev/null && [ $(jq -r '.success' <<< "$trackerSaveJson") -eq 1 ]) && return || { echo -e "Failed to upload gzip payload to Uptodown app updates tracker !!"; return 1; }

  rm -f /tmp/zipped.bin
}

# UpdatesTracker: ~/RE/Uptodown_v7.46/sources/p000/vy0.java.invokeSuspend()#L65
u2dCheckBatchAppUpdates() {
  u2dSyncInstalledApps apps_name apps_pkg apps_vcode apps_vname is_system_apps apks_sha256_sum apps_md5_sign apps_min_sdk || return 1
  trackerUpdatesJson=$(curl -sL "https://t.uptodown.app/eapi/v3/tracker/updates/${androidId}?identifier=${androidId}&id_plataforma=13&lang=en" -H "Identificador: Uptodown_Android" -H "Identificador-Version: $clientVersion" -H "User-Agent: ${userAgent}" -H "Authorization: Bearer ${u2dAuthToken}")
  if (jq -e 'has("success")' <<< "$trackerUpdatesJson" &>/dev/null && [ $(jq -r '.success' <<< "$trackerUpdatesJson") -eq 1 ]); then
    toatalAvailableAppUpdates=$(jq -r '.data.updates | length' <<< "$trackerUpdatesJson")
    [ $toatalAvailableAppUpdates -eq 0 ] && { echo -e "$good You are uptodate !!"; return 1; } || { jq -r '.data.updates' <<< "$trackerUpdatesJson"; return; }
  else
    echo -e "$notice Failed to check batch app updates !!"; return 1
  fi
}

# null value are accepted by app_name, app_vcode, app_vname, is_system_app and app_min_sdk. app_pkg, apk_sha256_sum and app_md5_sign must be populated.
apps_name=("WhatsApp" "Instagram" "Facebook")
apps_pkg=(com.whatsapp com.instagram.android com.facebook.katana)
apps_vcode=(264707249 386215139 707414448)
apps_vname=("2.26.47.72" "456.1.0.56.78" "587.0.0.39.55")
is_system_apps=(0 0 0)  # 0 = false; 1 = true
apks_sha256_sum=(ef6878c7eecef97362f9c63b264e782e887c70e009e79717ca703bdd01ec1287 f775eea912848d2f1ef6a0e9ec486d5fc7fbbd051e999fd8729758115eefc7a4 8c71c8a0a8353c4cff28d0de80a806dc4729d801eb05b6aaa42c37c8bbdfbd44)  # apk file checksum
apps_md5_sign=(556c6019249bbc0cab70495178d3a9d1 f9cf2124dfaaccc45e7e3f739eca55ae 3fad024f2dcbe3ee693c96f350f8e376)  # app signing certificate hash
apps_min_sdk=(23 28 26)
#u2dCheckBatchAppUpdates

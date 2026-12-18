#!/bin/bash

# Copyright (C) 2025, Arghyadeep Mondal <github.com/arghya339>

codebergSearch() {
  codebergReposUrl="https://codeberg.org/api/v1/repos"
  while true; do read -r -p ">> Enter repoName: " repoName; [[ "$repoName" =~ ^[Qq] ]] && repoName=; break; [ -n "$repoName" ] && break || echo -e "$notice Please enter a valid repoName!"; done
  if [ -n "$repoName" ]; then
    repo_name=$(echo $repoName  | sed 's/ /%20/g')
    page=1
    items_per_page=30
    sort=stars  # sort search results by most stars
    order=desc  # order search results "descending" (highest to lowest)
    curl -fsL "https://codeberg.org/" >/dev/null 2>&1
    [ ${PIPESTATUS[0]} -ne 0 ] && { open "https://status.codeberg.org/status/codeberg"; return 1; break; }
    while true; do
      searchUrl="$codebergReposUrl/search?q=${repo_name}&page=${page}&limit=${items_per_page}&sort=${sort}&order=${order}"
      searchDataJson=$(curl -sL "$searchUrl" | jq -r '.data.[]')
      full_names=($(jq -r '.full_name' <<< "$searchDataJson"))
      mapfile -t descriptions < <(jq -r '.description' <<< "$searchDataJson")
      mapfile -t languages < <(jq -r '.language' <<< "$searchDataJson")
      websites=($(jq -r '.website' <<< "$searchDataJson"))
      stars_counts=($(jq -r '.stars_count' <<< "$searchDataJson"))
      forks_counts=($(jq -r '.forks_count' <<< "$searchDataJson"))
      created_ats=($(jq -r '.created_at' <<< "$searchDataJson"))
      updated_ats=($(jq -r '.updated_at' <<< "$searchDataJson"))
      has_releasess=($(jq -r '.has_releases' <<< "$searchDataJson"))
      mapfile -t topicss < <(jq -r '.topics.[]' <<< "$searchDataJson")
      availableRepo=()
      for ((i=0; i<${#full_names[@]}; i++)); do
        availableRepo+=("${full_names[i]} - ${descriptions[i]}")
      done
      [ $page -ne 1 ] && availableRepo+=(Previous)
      availableRepo+=(Next)
      buttons=("<Select>" "<Back>")
      if menu availableRepo buttons; then
        if [ "${availableRepo[selected_option_idx]}" == "Previous" ]; then
          ((page--))
        elif [ "${availableRepo[selected_option_idx]}" == "Next" ]; then
          ((page++))
        else
          full_name="${full_names[selected_option_idx]}"
          echo "selected: $full_name"
          return
          break
        fi
      else
        return 1
        break
      fi
    done
  else
    return 1
  fi
}

# Codeberg api is explicitly blocking search queries with 429 (Too Many Requests)
codebergWebSearch() {
  codebergReposUrl="https://codeberg.org/api/v1/repos"
  while true; do read -r -p ">> Enter repoName: " repoName; [[ "$repoName" =~ ^[Qq] ]] && repoName=; break; [ -n "$repoName" ] && break || echo -e "$notice Please enter a valid repoName!"; done
  if [ -n "$repoName" ]; then
    repo_name=$(echo $repoName  | sed 's/ /%20/g')
    curl -fsL "https://codeberg.org/" &>/dev/null
    [ ${PIPESTATUS[0]} -ne 0 ] && { open "https://status.codeberg.org/status/codeberg"; return 1; }
    page=1
    while true; do
      searchJson=$(curl -sL "https://codeberg.org/explore/repos?q=gadgetbridge&only_show_relevant=true&sort=moststars&page=${page}" | pup '.flex-list json{}' | jq '[.[]? | .[]? | .[]? | select(.class=="flex-item") | {full_name: ([.. | objects | select(.class=="text primary name" and (.href|test("^/[^/]+/[^/]+$"))) | .href | ltrimstr("/")] | first), language: ([.. | objects | select(.class=="flex-text-inline" and (.href//""|test("language="))) | .text] | first), stars_count: ([.. | objects | select(.class=="flex-text-inline" and ((.["aria-label"]//"")|test(" stars?$"))) | .["aria-label"]] | first // "0" | split(" ")[0] | tonumber), forks_count: ([.. | objects | select(.class=="flex-text-inline" and ((.["aria-label"]//"")|test(" forks?$"))) | .["aria-label"]] | first // "0" | split(" ")[0] | tonumber), description: ([.. | objects | select(.class=="flex-item-body" and (.text//""|length>0)) | .text] | first), topics: ([.. | objects | select(.class=="repo-topics") | .children[]? | objects | select(.class=="ui label") | .text] | unique), updated_at: ([.. | objects | select(.datetime) | .datetime] | first), has_archived: (any(.. | objects; .text=="Archived"))}]')
      full_names=($(jq -r '.[].full_name' <<< "$searchJson"))
      mapfile -t descriptions < <(jq -r '.[].description' <<< "$searchJson")
      mapfile -t languages < <(jq -r '.[].language' <<< "$searchJson")
      stars_counts=($(jq -r '.[].stars_count' <<< "$searchJson"))
      forks_counts=($(jq -r '.[].forks_count' <<< "$searchJson"))
      updated_ats=($(jq -r '.[].updated_at' <<< "$searchJson"))
      has_archiveds=($(jq -r '.[].has_archived' <<< "$searchDataJson"))
      mapfile -t topicss < <(jq -r '.[].topics[]' <<< "$searchDataJson")
      availableRepo=()
      for ((i=0; i<${#full_names[@]}; i++)); do
        description=$(html2text <<< "${descriptions[i]}")
        availableRepo+=("${full_names[i]} - $description")
      done
      [ $page -ne 1 ] && availableRepo+=(Previous)
      availableRepo+=(Next)
      if menu availableRepo bButtons; then
        if [ "${availableRepo[selected_option_idx]}" == "Previous" ]; then
          ((page--))
        elif [ "${availableRepo[selected_option_idx]}" == "Next" ]; then
          ((page++))
        else
          full_name="${full_names[selected_option_idx]}"
          echo "selected: $full_name"
          return
        fi
      else
        return 1
      fi
    done
  else
    return 1
  fi
}

codebergLatestReleases() {
  codebergLatestReleasesUrl="$codebergReposUrl/${full_name}/releases/latest"
  latestReleasesJson=$(curl -sL "$codebergLatestReleasesUrl")
  assets_names=($(jq -r '.assets.[].name' <<< "$latestReleasesJson"))
  assets_sizes=($(jq -r '.assets.[].size' <<< "$latestReleasesJson"))
  download_counts=($(jq -r '.assets.[].download_count' <<< "$latestReleasesJson"))
  created_ats=($(jq -r '.assets.[].created_at' <<< "$latestReleasesJson"))
  browser_download_urls=($(jq -r '.assets.[].browser_download_url' <<< "$latestReleasesJson"))
  declare -a assets
  for ((i=0; i<${#assets_names[@]}; i++)); do
    assets+=("📦 ${assets_names[i]} | 💾 ${assets_sizes[i]} B | ${download_counts[i]}↓ | 📅 ${created_ats[i]}")
  done
  buttons=("<Select>" "<Back>")
  if menu assets buttons; then
    assets_name="${assets_names[selected_option_idx]}"
    dlUrl="${browser_download_urls[selected_option_idx]}"
    echo -e "dlUrl: ${Blue}$dlUrl${Reset}"
    fileName="$assets_name"
    filePath="$Download/$fileName"
    return
  else
    return 1
  fi
}

#full_name="forgejo/forgejo"
#full_name="Freeyourgadget/Gadgetbridge"
codebergReleases() {
  codebergReleasesUrl="$codebergReposUrl/${full_name}/releases"
  page=1
  while true; do
    releasesJson=$(curl -sL "$codebergReleasesUrl?page=$page")
    releasesCount=$(jq -r 'length' <<< "$releasesJson")
    releases_names=(); changelogs=(); html_urls=(); created_ats=(); author_usernames=(); releases_assets=(); releases=()
    for ((i=0; i<releasesCount; i++)); do
      releases_names[i]="$(jq -r ".[$i].name" <<< "$releasesJson")"
      changelogs[i]="$(jq -r ".[$i].body" <<< "$releasesJson")"
      html_urls+=($(jq -r ".[$i].html_url" <<< "$releasesJson"))
      created_ats+=($(jq -r ".[$i].created_at" <<< "$releasesJson"))
      author_usernames+=($(jq -r ".[$i].author.username" <<< "$releasesJson"))
      releases_assets[i]="$(jq -r ".[$i].assets" <<< "$releasesJson")"
      releases+=("${releases_names[i]} | ${created_ats[i]} | ${author_usernames[i]}")
    done
    [ $page -ne 1 ] && releases+=(Previous)
    releases+=(Next)
    buttons=("<Select>" "<Back>")
    if menu releases buttons; then
      if [ "${releases[selected_option_idx]}" == "Previous" ]; then
        ((page--))
      elif [ "${releases[selected_option_idx]}" == "Next" ]; then
        ((page++))
      else
        selected_assets="${releases_assets[selected_option_idx]}"
        assetsCount=$(jq -r 'length' <<< "$selected_assets")
        declare -a assets_names assets_sizes download_counts created_ats browser_download_urls
        for ((i=0; i<${assetsCount}; i++)); do
          assets_names+=($(jq -r ".[$i].name" <<< "$selected_assets"))
          assets_sizes+=($(jq -r ".[$i].size" <<< "$selected_assets"))
          download_counts+=($(jq -r ".[$i].download_count" <<< "$selected_assets"))
          created_ats+=($(jq -r ".[$i].created_at" <<< "$selected_assets"))
          browser_download_urls+=($(jq -r ".[$i].browser_download_url" <<< "$selected_assets"))
        done
        declare -a assets
        for ((i=0; i<${#assets_names[@]}; i++)); do
          assets+=("📦 ${assets_names[i]} | 💾 ${assets_sizes[i]} B | ${download_counts[i]}↓ | 📅 ${created_ats[i]}")
        done
        buttons=("<Select>" "<Back>")
        if menu assets buttons; then
          assets_name="${assets_names[selected_option_idx]}"
          dlUrl="${browser_download_urls[selected_option_idx]}"
          echo -e "dlUrl: ${Blue}$dlUrl${Reset}"
          fileName="$assets_name"
          filePath="$Download/$fileName"
          return
          break
        else
          return 1
          break
        fi
      fi
    else
      return 1
      break
    fi
  done
}

iodPackagesIndex() {
  #$baseUrl/fdroid/index/apk/$pkg
  packagesJson=$(curl -sL "$baseUrl/fdroid/api/v1/packages/$pkg")
  mapfile -t versionNames < <(jq -r '.packages[].versionName' <<< "$packagesJson")
  mapfile -t versionCodes < <(jq -r '.packages[].versionCode' <<< "$packagesJson")
  declare -a versionsList
  for ((i=0; i<${#versionNames[@]}; i++)); do
    versionsList+=("${versionNames[i]} (${versionCodes[i]})")
  done
  buttons=("<Select>" "<Back>")
  if menu versionsList buttons; then
    versionName="${versionNames[selected_option_idx]}"
    versionCode="${versionCodes[selected_option_idx]}"
    dlUrl="$baseUrl/fdroid/repo/${pkg}_$versionCode.apk"
    fileName="${appName}_v$versionName-$versionCode.apk"
    filePath="$Download/$fileName"
    echo -e "dlUrl: ${Blue}$dlUrl${Reset}\nfileName: $fileName"
    return
  else
    return 1
  fi
}

IzzyOnDroidSearch() {
  baseUrl="https://apt.izzysoft.de"
  buttons=("<IzzyOnDroid>" "<F-Droid Archive>"); confirmPrompt "Select repo:" "buttons" && repo=iod || repo=archive
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  if [ -n "$appName" ]; then
    app_name=$(echo "$appName" | sed 's/ /+/g')
    page=1
    appsPerPage=10  # possible value: 10 / 25 / 50 / 100
    while true; do
      searchUrl="$baseUrl/fdroid/index.php/list/page/$page?repo=$repo;searchterm=$app_name;doFilter=1;limit=$appsPerPage"
      izzysoftHTML=$(curl -sL "$searchUrl")
      approwJson=$(pup 'div.approw json{}' <<< "$izzysoftHTML")
      mapfile -t appNames < <(jq -r '.. | select(.class? == "boldname") | .text' <<< "$approwJson")  # appName
      mapfile -t versionAddeds < <(jq -r '.. | select(.class? == "minor-details") | .text | select(test(" / [0-9]{4}-[0-9]{2}-[0-9]{2}"))' <<< "$approwJson")  # versionName / addedOn
      mapfile -t versionNames < <(jq -r '.. | select(.class? == "minor-details") | .text | select(test(" / [0-9]{4}")) | split(" / ")[0]' <<< "$approwJson")  # versionName
      mapfile -t addedOns < <(jq -r '.. | select(.class? == "minor-details") | .text | select(test(" / [0-9]{4}")) | split(" / ")[1]' <<< "$approwJson")  # addedOn
      mapfile -t Licenses < <(jq -r '.. | select(.class? == "minor-details") | .text | select(test(" / [0-9]{4}") | not)' <<< "$approwJson")  # License
      mapfile -t Descriptions < <(jq -r '.. | select(.class? == "appdetailcell" and .text?) | .text' <<< "$approwJson")  # appDescription
      mapfile -t detailsUrls < <(jq -r '.. | select(.text? == "Details") | .href' <<< "$approwJson")  # Details Url
      mapfile -t downloadUrls < <(jq -r '.. | select(.text? == "Download") | .href' <<< "$approwJson")  # Download Url
      mapfile -t webUrls < <(jq -r '.. | select(.text? == "Web") | .href' <<< "$approwJson")  # Web Url
      mapfile -t sourceUrls < <(jq -r '.. | select(.text? == "Source") | .href' <<< "$approwJson")  # SourceCode Url
      mapfile -t trackerUrls < <(jq -r '.. | select(.text? == "Tracker") | .href' <<< "$approwJson")  # issueTracker Url
      mapfile -t changelogUrls < <(jq -r '.. | select(.text? == "Changelog") | .href' <<< "$approwJson")  # Changelog Url
      appsList=()
      for ((i=0; i<${#appNames[@]}; i++)); do
        [ "$repo" == "iod" ] && appsList+=("${appNames[i]} | ${Descriptions[i]} | ${versionAddeds[i]}") || appsList+=("${appNames[i]} | ${versionAddeds[i]}")
      done
      pagerrowJson=$(pup 'div.pagerrow json{}' <<< "$izzysoftHTML" | jq -r '.[].children.[].children.[]')
      firstUrl=$(jq 'select(.children?[0].alt? == "|«") | .href' <<< "$pagerrowJson")  # firstPageUrl
      leftUrl=$(jq 'select(.children?[0].alt? == "«") | .href' <<< "$pagerrowJson")  # prevPageUrl
      rightUrl=$(jq 'select(.children?[0].alt? == "»") | .href' <<< "$pagerrowJson")  # nextPageUrl
      lastUrl=$(jq 'select(.children?[0].alt? == "»|") | .href' <<< "$pagerrowJson")  # lastPageUrl
      [ -n "$firstUrl" ] && appsList+=(First)
      [ -n "$leftUrl" ] && appsList+=(Prev)
      [ -n "$rightUrl" ] && appsList+=(Next)
      [ -n "$lastUrl" ] && appsList+=(Last)
      buttons=("<Select>" "<Back>")
      if menu appsList buttons; then
        if [ "${appsList[selected_option_idx]}" == "First" ]; then
          page=1
        elif [ "${appsList[selected_option_idx]}" == "Prev" ]; then
          ((page--))
        elif [ "${appsList[selected_option_idx]}" == "Next" ]; then
          ((page++))
        elif [ "${appsList[selected_option_idx]}" == "Last" ]; then
          page=$(awk -F'/page/|\\?' '{print $2}' <<< "$lastUrl")
        else
          downloadUrl="${downloadUrls[selected_option_idx]}"
          [ "$repo" == "iod" ] && dlUrl="$baseUrl/fdroid/$downloadUrl" || dlUrl="$downloadUrl"
          pkg=$(basename "$dlUrl" | cut -d'_' -f1)
          appName="${appNames[selected_option_idx]}"
          versionName="${versionNames[selected_option_idx]}"
          versionCode="${versionCodes[selected_option_idx]}"
          [ -z "$versionCode" ] && { versionCode="${downloadUrl##*_}"; versionCode="${versionCode%.apk}"; }
          sourceUrl=${sourceUrls[selected_option_idx]}
          if [ "$repo" == "iod" ]; then
            echo -e "sourceUrl: $sourceUrl\npkgName: $pkg"
            iodPackagesIndex
          else
            echo -e "dlUrl: ${Blue}$dlUrl${Reset}\nsourceUrl: $sourceUrl\npkgName: $pkg"
            fileName="${appName}_v$versionName-$versionCode.apk"
            filePath="$Download/$fileName"
            echo "fileName: $fileName"
          fi
          return
          break
        fi
      else
        return 1
      fi
    done
  else
    return 1
  fi
}

sf() {
  sfDomain="https://sourceforge.net"
  while true; do read -r -p ">> Enter projectName: " projectName; [[ "$projectName" =~ ^[Qq] ]] && projectName=; break; [ -n "$projectName" ] && break || echo -e "$notice Please enter a valid projectName!"; done
  if [ -n "$projectName" ]; then
    #$sfDomain/projects/$projectName/rss?path=/
    baseUrl="$sfDomain/projects"
    filesUrl="$baseUrl/$projectName/files"
    while true; do
      if ! curl -fsL "$filesUrl" &>/dev/null; then
        if [ $isAndroid == true ]; then termux-open-url "$filesUrl"; elif [ $isMacOS == true ]; then open "$filesUrl"; else xdg-open "$filesUrl"; fi
        return 1
        break
      fi
      filesHtml=$(curl -sL "$filesUrl")
      filesJson=$(pup '#files_list tbody tr[class^="folder"], #files_list tbody tr[class^="file"] json{}' <<< "$filesHtml")

      filesTitle=($(jq -r '.[].title' <<< "$filesJson"))
      filesUrls=($(jq -r '.[].children[0].children[0].href' <<< "$filesJson"))
      fileTypes=($(jq -r '.[].class' <<< "$filesJson"))
      mapfile -t modifiedTime < <(jq -r '.[].children[1].children[0].title' <<< "$filesJson")
      downloadsCount=($(jq -r '.[] | .children[3].children[1].children[0].children[0].text? // .children[3].children[1].children[0].text? // "0"' <<< "$filesJson"))
      parentFolder=$(pup '#parent_folder a attr{href}' <<< "$filesHtml")

      [ -n "$parentFolder" ] && items=("Parent folder") || items=()
      for ((i=0; i<${#filesTitle[@]}; i++)); do
        items+=("${filesTitle[i]} | ${fileTypes[i]} | ${modifiedTime[i]} | ${downloadsCount[i]}")
      done

      buttons=("<Select>" "<Back>")
      if menu items buttons; then
        if [ "${items[selected_option_idx]}" == "Parent folder" ]; then
          filesUrl="$(dirname "$filesUrl")/"
          echo -e "parentFolderUrl: ${Blue}$filesUrl${Reset}"
          continue
        else
          [ -n "$parentFolder" ] && selected=$((selected_option_idx-1))
          fileTitle="${filesTitle[selected]}"
          fileType="${fileTypes[selected]}"
          filesUrl="${filesUrls[selected]}"
          if [ "$fileType" == "file" ]; then
            fileSize=$(jq --arg filename "$fileTitle" -r '.[] | select(.title == $filename) | .children[2].text' <<< "$filesJson")
            dlUrl=$(curl -sL -I "$filesUrl" | grep -i "location:" | tail -1 | sed 's/location: //i' | tr -d '\r')
            fileName="$fileTitle"
            filePath="$Download/$fileName"
            echo -e "fileSize: $fileSize\ndlUrl: ${Blue}$dlUrl${Reset}\nfileName: $fileName"
            return
            break
          else
            filesUrl="$sfDomain/$filesUrl"
            echo -e "folderUrl: ${Blue}$filesUrl${Reset}"
            continue
          fi
        fi
      else
        return 1
      fi
    done
  else
    return 1
  fi
}

# Dynamic Download-Token Generation JavaScript: https://apkcombo.com/wp-content/themes/apkcombo/assets/js/site-shell.js?ver=1795296263
APKComboDlTokenGen() {
  reqToken=$(openssl rand -hex 16)
  dlUrl=$(curl -sX POST -o /dev/null -w '%{redirect_url}' "$versionUrl" -A "$USER_AGENT" -d "soqplay_download_file=$fileHash" -d "soqplay_download_request=$reqToken")
  fileName=$(curl -sI "$dlUrl" | awk -F'filename=' 'tolower($0) ~ /content-disposition/ {gsub(/["\r]/,"",$2); print $2; exit}')
}

APKComboVariants() {
  variantsJson=$(curl -sL -A "$USER_AGENT" --doh-url "$cloudflareDOH" "$versionUrl" | pup 'section.ak-dlpanel json{}' | jq -c '[.[0] | {arch: (.children[] | select(.class? // "" | test("ak-dlpanel__arch")) | .text), name: ([.. | select(.id? == "ak-dlrow-name") | .text] | .[0] | sub("\\s*\\d+(\\.\\d+)+"; "")), version: ([.. | select(.id? == "ak-dlrow-name") | .. | select(.tag? == "bdi") | .text] | .[0]), type: ([.. | select(.class? // "" | test("ak-badge")) | .text] | first), size: ([.. | select(.class? // "" | test("ak-dlrow__m")) | .. | select(.tag? == "bdi") | .text] | .[0]), android: ([.. | select(.class? // "" | test("ak-dlrow__m")) | .. | select(.tag? == "bdi") | .text] | .[1]), free: ([.. | select(.tag? == "span" and (.text // "" | test("^Free$")))] | length > 0), hash: (.. | select(.tag? == "input" and .name? == "soqplay_download_file") | .value)}]') #> variants.json
  mapfile -t archs < <(jq -r '.[].arch' <<< "$variantsJson")
  mapfile -t appNames < <(jq -r '.[].name' <<< "$variantsJson")
  mapfile -t versionNames < <(jq -r '.[].version' <<< "$variantsJson")
  vtypes=($(jq -r '.[].type' <<< "$variantsJson"))
  mapfile -t sizes < <(jq -r '.[].size' <<< "$variantsJson")
  mapfile -t minAndroids < <(jq -r '.[].android' <<< "$variantsJson")
  fileHashs=($(jq -r '.[].hash' <<< "$variantsJson"))

  declare -a variantsList
  for ((i=0; i<${#versionNames[@]}; i++)); do
    variantsList+=("${versionNames[i]} | ${minAndroids[i]} | ${archs[i]} | ${vtypes[i]} | ${sizes[i]}")
  done
  buttons=("<Select>" "<Back>")
  if menu variantsList buttons fileHashs; then
    version="${versionNames[selected_option_idx]}"
    arch="${archs[selected_option_idx]}"
    vtype="${vtypes[selected_option_idx]}"
    fileHash="${fileHashs[selected_option_idx]}"
    APKComboDlTokenGen
    echo -e "dlUrl: ${Blue}$dlUrl${Reset}"
    [ "$vtype" == "APK" ] && file_ext="apk" || file_ext="apks"
    filePath="$Download/$fileName"
    apkPath="$filePath"
    return
  else
    return 1
  fi
}

APKComboVersions() {
  oldVersionsUrl="${appUrl}old-versions/"
  versionsJson=$(curl -sL -A "$USER_AGENT" --doh-url "$cloudflareDOH" "$oldVersionsUrl" | pup 'section.ak-ver-group json{}' | jq '[.[0].children[1:] | .[] | {version: .children[0].children[0].children[0].text, type: .children[0].children[1].text, latest: (.class | contains("is-latest")), date: .children[2].text | split(" . ")[0], size: .children[3].children[0].text, android: .children[4].children[0].text | sub("Android "; ""), url: .children[5].href}]') #> versions.json
  mapfile -t versions < <(jq -r '.[].version' <<< "$versionsJson")
  mapfile -t versionsN < <(jq -r '.[].version' <<< "$versionsJson" | cut -d'v' -f2)
  fileTypes=($(jq -r '.[].type' <<< "$versionsJson"))
  mapfile -t dates < <(jq -r '.[].date' <<< "$versionsJson")
  mapfile -t sizes < <(jq -r '.[].size' <<< "$versionsJson")
  mapfile -t minAndroids < <(jq -r '.[].android' <<< "$versionsJson")
  versionsUrl=($(jq -r '.[].url' <<< "$versionsJson"))
  declare -a versionsList
  for ((i=0; i<${#versions[@]}; i++)); do
    versionsList+=("${versionsN[i]} | ${minAndroids[i]} | ${fileTypes[i]} | ${dates[i]} | ${sizes[i]}")
  done
  buttons=("<Select>" "<Back>")
  if menu versionsList buttons versionsUrl; then
    versionUrl="${versionsUrl[selected_option_idx]}"
    echo -e "versionUrl: ${Blue}$versionUrl${Reset}"
    APKComboVariants
    return
  else
    return 1
  fi
}

APKComboSearch() {
  baseUrl="https://apkcombo.com"
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  if [ -n "$appName" ]; then
    app_name=$(echo "$appName" | sed 's/ /-/g')
    #https://apkcombo.com/wp-json/apkcombo/v1/ajax?action=apkt_autocomplete&layout=header&lang=en&q=instagram
    searchUrl="$baseUrl/wp-json/apkcombo/v1/ajax?action=apkt_autocomplete&layout=header&lang=en&q=$app_name"
    searchJson=$(curl -sL -A "$USER_AGENT" --doh-url "$cloudflareDOH" "$searchUrl")
    totalApps=$(jq '.results | length' <<< "$searchJson")
    mapfile -t appNames < <(jq -r '.results[].title' <<< "$searchJson")  # appName
    appUrls=($(jq -r '.results[].url' <<< "$searchJson"))  # appUrl
    mapfile -t metas < <(jq -r '.results[].meta' <<< "$searchJson")  # appMetadata
    declare -a appsList
    for ((i=0; i<${totalApps}; i++)); do
      appsList+=("${appNames[i]} | $(html2text -utf8 <<< "${metas[i]}")")
    done
    buttons=("<Select>" "<Back>")
    if menu appsList buttons appUrls; then
      appName="${appNames[selected_option_idx]}"
      appUrl="${appUrls[selected_option_idx]}"
      echo -e "appUrl: ${Blue}$appUrl${Reset}"
      APKComboVersions
      return
    else
      return 1
    fi
  else
    return 1
  fi
}

aptoideSearch() {
  # baseUrl: https://github.com/Aptoide/aptoide-client-v8/blob/master/gradle.properties#L31 + https://github.com/Aptoide/aptoide-client-v8/blob/master/gradle.properties#L26 | https + ws75.aptoide.com
  # apiUrl: baseUrl + https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/V7.java | https://ws75.aptoide.com + /api/7/
  aptoideApi="https://ws75.aptoide.com/api/7"
  # src: https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/ListSearchAppsRequest.java
  aptoideSearchAPI="$aptoideApi/listSearchApps"
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  if [ -n "$appName" ]; then
    app_name=$(echo "$appName" | sed 's/ /-/g')
    searchJson=$(curl -sL "$aptoideSearchAPI?query=$app_name")
    appsCount=$(jq -r '.datalist.count' <<< "$searchJson")
    appsId=($(jq -r '.datalist.list.[].id' <<< "$searchJson"))
    mapfile -t appNames < <(jq -r '.datalist.list.[].name' <<< "$searchJson")
    packages=($(jq -r '.datalist.list.[].package' <<< "$searchJson"))
    sizes=($(jq -r '.datalist.list.[].size' <<< "$searchJson"))
    icons=($(jq -r '.datalist.list.[].icon' <<< "$searchJson"))
    mapfile -t addedTimes < <(jq -r '.datalist.list.[].added' <<< "$searchJson")
    mapfile -t modifiedTimes < <(jq -r '.datalist.list.[].modified' <<< "$searchJson")
    mapfile -t updatedTimes < <(jq -r '.datalist.list.[].updated' <<< "$searchJson")
    developerIds=($(jq -r '.datalist.list.[].developer.id' <<< "$searchJson"))
    mapfile -t developerNames < <(jq -r '.datalist.list.[].developer.name' <<< "$searchJson")
    mapfile -t vernames < <(jq -r '.datalist.list.[].file.vername' <<< "$searchJson")
    vercodes=($(jq -r '.datalist.list.[].file.vercode' <<< "$searchJson"))
    md5sums=($(jq -r '.datalist.list.[].file.md5sum' <<< "$searchJson"))  # file integrity
    filesizes=($(jq -r '.datalist.list.[].file.filesize' <<< "$searchJson"))
    sha1s=($(jq -r '.datalist.list.[].file.signature.sha1' <<< "$searchJson"))  # file signature
    mapfile -t owners < <(jq -r '.datalist.list.[].file.signature.owner' <<< "$searchJson")  # signature owner
    paths=($(jq -r '.datalist.list.[].file.path' <<< "$searchJson"))
    malwareRanks=($(jq -r '.datalist.list.[].file.malware.rank' <<< "$searchJson"))
    downloads=($(jq -r '.datalist.list.[].stats.pdownloads' <<< "$searchJson"))
    avgRatings=($(jq -r '.datalist.list.[].stats.prating.avg' <<< "$searchJson"))
    totalRatings=($(jq -r '.datalist.list.[].stats.prating.total' <<< "$searchJson"))
    mapfile -t obbs < <(jq -r '.datalist.list.[].obb' <<< "$searchJson")
    appsList=()
    for ((i=0; i<$appsCount; i++)); do
      Trusted=
      [ "${malwareRanks[i]}" == "TRUSTED" ] && Trusted="✔" || Trusted="✘"
      appsList+=("${appNames[i]} | ⚒ ${developerNames[i]} | ${downloads[i]}↓ | ${avgRatings[i]}★ | ⬆ ${totalRatings[i]} | $Trusted")
    done
    buttons=("<Select>" "<Back>")
    if menu appsList buttons; then
      appId="${appsId[selected_option_idx]}"
      appName="${appNames[selected_option_idx]}"
      echo "appName: $appName"
      return
    else
      return 1
    fi
  else
    return 1
  fi
}

aptoideListAppVersions() {
  # src: https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/listapps/ListAppVersionsRequest.java
  aptoideListAppVersionsAPI="$aptoideApi/listAppVersions"
  listAppVersionsJson=$(curl -sL "$aptoideListAppVersionsAPI/app_id=$appId" | jq -r '.list.[]') #> listAppVersions.json
  fileIds=($(jq -r '.id' <<< "$listAppVersionsJson"))
  mapfile -t vernames < <(jq -r '.file.vername' <<< "$listAppVersionsJson")
  vercodes=($(jq -r '.file.vercode' <<< "$listAppVersionsJson"))
  md5sums=($(jq -r '.file.md5sum' <<< "$listAppVersionsJson"))
  filesizes=($(jq -r '.file.filesize' <<< "$listAppVersionsJson"))
  mapfile -t addeds < <(jq -r '.file.added' <<< "$listAppVersionsJson")
  malwareRanks=($(jq -r '.file.malware.rank' <<< "$listAppVersionsJson"))
  sdks=($(jq -r '.file.hardware.sdk' <<< "$listAppVersionsJson"))
  mapfile -t screens < <(jq -r '.file.hardware.screen' <<< "$listAppVersionsJson")
  mapfile -t cpus < <(jq -r '.file.hardware.cpus.[]' <<< "$listAppVersionsJson")
  mapfile -t densities < <(jq -r '.file.hardware.densities.[]' <<< "$listAppVersionsJson")
  downloads=($(jq -r '.stats.downloads' <<< "$listAppVersionsJson"))
  mapfile -t obbs < <(jq -r '.obb' <<< "$listAppVersionsJson")
  declare -a versionsList
  for ((i=0; i<${#fileIds[@]}; i++)); do
    [ "${malwareRanks[i]}" == "TRUSTED" ] && Trusted="✔" || Trusted="✘"
    versionsList+=("${vernames[i]} (${vercodes[i]}) | ${sdks[i]} | ${cpus[i]} | ${densities[i]} | ${addeds[i]} | ${filesizes[i]} B | $Trusted")
  done
  buttons=("<Select>" "<Back>")
  if menu versionsList buttons; then
    appId="${fileIds[selected_option_idx]}"
    vername="${vernames[selected_option_idx]}"
    vercode="${vercodes[selected_option_idx]}"
    echo "selected: $vername ($vercode)"
    return
  else
    return 1
  fi
}

aptoideAppInfo() {
  # src: https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/GetAppRequest.java
  aptoideAppInfoAPI="$aptoideApi/getApp"
  appNodesJson=$(curl -sL "$aptoideAppInfoAPI?app_id=$appId" | jq -r '.nodes') #> appInfo.json
  appMetaDataJson=$(jq -r '.meta.data' <<< "$appNodesJson")
  id=$(jq -r '.id' <<< "$appMetaDataJson")
  name=$(jq -r '.name' <<< "$appMetaDataJson")
  package=$(jq -r '.package' <<< "$appMetaDataJson")
  size=$(jq -r '.size' <<< "$appMetaDataJson")
  icon=$(jq -r '.icon' <<< "$appMetaDataJson")
  added=$(jq -r '.added' <<< "$appMetaDataJson")
  modified=$(jq -r '.modified' <<< "$appMetaDataJson")
  updated=$(jq -r '.updated' <<< "$appMetaDataJson")
  age=$(jq -r '.age.pegi' <<< "$appMetaDataJson" | cut -d '-' -f 2)
  developerId=$(jq -r '.developer.id' <<< "$appMetaDataJson")
  developerName=$(jq -r '.developer.name' <<< "$appMetaDataJson")
  developerWebsite=$(jq -r '.developer.website' <<< "$appMetaDataJson")
  developerEmail=$(jq -r '.developer.email' <<< "$appMetaDataJson")
  userPrivacy=$(jq -r '.developer.privacy' <<< "$appMetaDataJson")
  vername=$(jq -r '.file.vername' <<< "$appMetaDataJson")
  vercode=$(jq -r '.file.vercode' <<< "$appMetaDataJson")
  md5sum=$(jq -r '.file.md5sum' <<< "$appMetaDataJson")
  filesize=$(jq -r '.file.filesize' <<< "$appMetaDataJson")
  sha1=$(jq -r '.file.signature.sha1' <<< "$appMetaDataJson")
  owner=$(jq -r '.file.signature.owner' <<< "$appMetaDataJson")
    CN=$(echo "$owner" | cut -d= -f2 | cut -d, -f1)
    OU=$(echo "$owner" | cut -d= -f3 | cut -d, -f1)
    O=$(echo "$owner" | cut -d= -f4 | cut -d, -f1)
    L=$(echo "$owner" | cut -d= -f5 | cut -d, -f1)
    ST=$(echo "$owner" | cut -d= -f6 | cut -d, -f1)
    C=$(echo "$owner" | cut -d= -f7)
  path=$(jq -r '.file.path' <<< "$appMetaDataJson")
  sdk=$(jq -r '.file.hardware.sdk' <<< "$appMetaDataJson")
  screen=$(jq -r '.file.hardware.screen' <<< "$appMetaDataJson")
  cpus=$(jq -r '.file.hardware.cpus.[]' <<< "$appMetaDataJson" | xargs)  # rm \n between abis
  densities=$(jq -r '.file.hardware.densities.[]' <<< "$appMetaDataJson")
  dependencies=$(jq -r '.file.hardware.dependencies.[].type' <<< "$appMetaDataJson")
  malwareRank=$(jq -r '.file.malware.rank' <<< "$appMetaDataJson")
  malwareValidatedDate=$(jq -r '.file.malware.reason.signature_validated.date' <<< "$appMetaDataJson")
  used_features=$(jq -r '.file.used_features.[]' <<< "$appMetaDataJson")
  used_permissions=$(jq -r '.file.used_permissions.[]' <<< "$appMetaDataJson")
  tags=$(jq -r '.media.keywords.[]' <<< "$appMetaDataJson")
  description=$(jq -r '.media.description' <<< "$appMetaDataJson")
  descSummary=$(jq -r '.media.summary' <<< "$appMetaDataJson")
  changelog=$(jq -r '.media.news' <<< "$appMetaDataJson")
  avg=$(jq -r '.stats.prating.avg' <<< "$appMetaDataJson")
  total=$(jq -r '.stats.prating.total' <<< "$appMetaDataJson")
  pdownloads=$(jq -r '.stats.pdownloads' <<< "$appMetaDataJson")
  aab=$(jq -r '.aab' <<< "$appMetaDataJson")
    [ $aab == null ] && ext="apk" || ext="aab"
  obb=$(jq -r '.obb' <<< "$appMetaDataJson")
    [ $obb == null ] && TYPE="APPLICATION" || TYPE="GAME"
  pay=$(jq -r '.pay' <<< "$appMetaDataJson")
  advertising=$(jq -r '.appcoins.advertising' <<< "$appMetaDataJson")
  billing=$(jq -r '.appcoins.billing' <<< "$appMetaDataJson")
  appVersionsListJson=$(jq -r '.versions.list' <<< "$appNodesJson")

  echo "$name - APK Information"
  [ $pay == null ] && echo "Free: Yes" || echo "Free: No"
  [ $advertising == false ] && echo "containsAds: No" || echo "containsAds: Yes"
  [ $billing == false ] && echo "InAppPurchases: No" || echo "InAppPurchases: $billing"
  echo "APK Version: $vername"
  echo "Package: $package"
  echo "Android compatability: $sdk"
  echo -e "Developer: [$developerName](${Blue}$developerWebsite${Reset})"
  echo -e "Privacy Policy: ${Blue}$userPrivacy${Reset}"
  #echo -e "Permissions:\n${used_permissions}"
  echo "Size: $size B"
  echo "Age: $age"
  echo "Downloads: $pdownloads"
  echo "Rating: ${avg}★"
  echo "Release Date: $added"
  echo "Min Screen: $screen"
  echo "Supported CPU: $cpus"
  echo "SHA1 Signature: $sha1"
  echo "Developer (CN): $CN"
  echo "Organizational Unit (OU): $OU"
  echo "Organization (O): $O"
  echo "Local (L): $L"
  echo "State/City (ST): $ST"
  echo "Country (C): $C"
  dlUrl="$path"
  echo -e "dlUrl: ${Blue}$dlUrl${Reset}"
  fileName="${name}_v$vername-$vercode.$ext"
  filePath="$Download/$fileName"
}
# curl -sL "https://ws75.aptoide.com/api/7/apps/getRecommended" | jq  # https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/GetRecommendedRequest.java
# curl -sL "https://ws75-cache.aptoide.com/api/7/listApps?sort=latest&limit=10" | jq  # https://github.com/Aptoide/aptoide-client-v8/blob/master/dataprovider/src/main/java/cm/aptoide/pt/dataprovider/ws/v7/ListAppsRequest.java

apkdoneSearch() {
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  if [ -n "$appName" ]; then
    app_name=$(sed 's/ /+/g' <<< "$appName")
    searchURL="https://apkdone.com/api/v1/search?q=${app_name}"
    searchJson=$(curl -sL "$searchURL")
    if [ $(jq '.data.apps | length' <<< "$searchJson") -ne 0 ]; then
      mapfile -t titles < <(jq -r '.data.apps[].title' <<< "$searchJson")
      hrefs=($(jq -r '.data.apps[].href' <<< "$searchJson"))
      mapfile -t developers < <(jq -r '.data.apps[].developer' <<< "$searchJson")
      ratings=($(jq -r '.data.apps[].rating' <<< "$searchJson"))
      isMods=($(jq -r '.data.apps[].mod' <<< "$searchJson"))
      mapfile -t ownerNames < <(jq -r '.data.apps[].ownerName' <<< "$searchJson")
      appsList=()
      for ((i=0; i<${#titles[@]}; i++)); do
        [ ${isMods[i]} == true ] && type="MOD" || type="STOCK"
        appsList+=("${titles[i]} | ${developers[i]} | ${type} | ${ratings[i]}★")
      done
      selected_app=0
      while true; do
        if menu appsList bButtons hrefs "" $selected_app; then
          selected_app=$selected_option_idx
          appURL="${hrefs[selected_app]}"
          dlPageURL="$appURL/download/"
          ownerName="${ownerNames[selected_app]}"
          return
          break
        else
          return 1
          break
        fi
      done
    else
      return 1
    fi
  else
    return 1
  fi
}

apkdoneSpec() {
  appPageHtml=$(curl -sL "$appURL")
  mapfile -t appData < <(pup 'body > div.page > div > div > div > main > article > div.app_view_wrp > div > div.app_view-first > div > ul > li > span text{}' <<< "$appPageHtml")
  datetime=$(pup 'body > div.page > div > div > div > main > article > div.box_grey.app_moreinfo > div > div:nth-child(1) > div > div.smf > ul > li:nth-child(1) > time text{}' <<< "$appPageHtml")
  echo -e "Android: ${appData[0]}\nVersion: ${appData[1]}\nSize: ${appData[2]}\nUpdated: ${datetime}"
  confirmPrompt "Do you want to download this app?" ynButtons && return 0 || return 1
}

dlAPKDONE() {
  dlPageHtml=$(curl -sL "$dlPageURL")
  fileTitle=$(pup 'body > div.page_file > div > div.box-file > h1 text{}' <<< "$dlPageHtml" | head -1)
  dlURL="https://apkdone.com/uploads/apps/$fileTitle"
  dlUrl=$dlURL; fileName=$fileTitle; filePath="$Download/$fileName"
  [ -n "$fileTitle" ] && return 0 || return 1
}

liteapksSearch() {
  liteapksWPPostsAPI="https://liteapks.com/wp-json/wp/v2/posts"
  while true; do read -r -p ">> Enter appName: " appName; [[ "$appName" =~ ^[Qq] ]] && appName=; break; [ -n "$appName" ] && break || echo -e "$notice Please enter a valid appName!"; done
  if [ -n "$appName" ]; then
    app_name=$(echo "$appName" | sed 's/ /-/g')
    page=1
    items_per_page=30
    while true; do
      searchUrl="$liteapksWPPostsAPI?search=${app_name}&page=${page}&per_page=${items_per_page}"
      searchJson=$(curl -sL -A "$USER_AGENT" "$searchUrl" | jq -r '.[]')
      postsId=($(jq -r '.id' <<< "$searchJson"))
      dates=($(jq -r '.date' <<< "$searchJson"))
      slugs=($(jq -r '.slug' <<< "$searchJson"))
      links=($(jq -r '.link' <<< "$searchJson"))
      mapfile -t titles < <(jq -r '.title.rendered' <<< "$searchJson")
      icons=($(jq -r '.yoast_head_json.og_image.[].url' <<< "$searchJson"))
      mapfile -t authors < <(jq -r '.yoast_head_json.author' <<< "$searchJson")
      authorsImages=($(jq -r '.yoast_head_json.schema."@graph".[].image.url' <<< "$searchJson"))
      thumbnails=($(jq -r '.thumbnail' <<< "$searchJson"))
      mapfile -t mods < <(jq -r '.mod' <<< "$searchJson")
      mapfile -t versions < <(jq -r '.version' <<< "$searchJson")
      mapfile -t sizes < <(jq -r '.size' <<< "$searchJson")
      views=($(jq -r '.views' <<< "$searchJson"))
      rating_avgs=($(jq -r '.rating_avg' <<< "$searchJson"))
      appsList=()
      for ((i=0; i<${#postsId[@]}; i++)); do
        appsList+=("${titles[i]} | ${mods[i]} | v${versions[i]} | ${rating_avgs[i]}★")
      done
      [ $page -ne 1 ] && appsList+=("<")
      appsList+=(">")
      if menu appsList bButtons; then
        if [ "${appsList[selected_option_idx]}" == "<" ]; then
          ((page--))
        elif [ "${appsList[selected_option_idx]}" == ">" ]; then
          ((page++))
        else
          postId="${postsId[selected_option_idx]}"
          slug="${slugs[selected_option_idx]}"
          link="${links[selected_option_idx]}"
          title="${titles[selected_option_idx]}"
          echo -e "$info selected: $title\n$info appUrl: ${Blue}$link${Reset}"
          return
          break
        fi
      else
        return 1
        break
      fi
    done
  else
    return 1
  fi
}

liteapksAppDetails() {
  slugUrl="$liteapksWPPostsAPI?slug=$slug"
  slugJson=$(curl -sL -A "$USER_AGENT" "$slugUrl" | jq -r '.[]')
  postId=$(jq -r '.id' <<< "$slugJson")
  date=$(jq -r '.date' <<< "$slugJson")
  slug=$(jq -r '.slug' <<< "$slugJson")
  link=$(jq -r '.link' <<< "$slugJson")
  title=$(jq -r '.title.rendered' <<< "$slugJson")
  icon=$(jq -r '.yoast_head_json.og_image.[].url' <<< "$slugJson")
  author=$(jq -r '.yoast_head_json.author' <<< "$slugJson")
  authorsImage=$(jq -r '.yoast_head_json.schema."@graph".[].image.url' <<< "$slugJson")
  thumbnail=$(jq -r '.thumbnail' <<< "$slugJson")
  mod=$(jq -r '.mod' <<< "$slugJson")
  version=$(jq -r '.version' <<< "$slugJson")
  size=$(jq -r '.size' <<< "$slugJson")
  view=$(jq -r '.views' <<< "$slugJson")
  rating_avg=$(jq -r '.rating_avg' <<< "$slugJson")
  category=$(jq -r '._links."wp:term"[] | select(.taxonomy == "category") | .href' <<< "$slugJson")
  developer=$(jq -r '._links."wp:term"[] | select(.taxonomy == "developer") | .href' <<< "$slugJson")
  app_type=$(jq -r '._links."wp:term"[] | select(.taxonomy == "app_type") | .href' <<< "$slugJson")
  categoryName=$(curl -sL -A "$USER_AGENT" "$category" | jq -r '.[].name')
  developerName=$(curl -sL -A "$USER_AGENT" "$developer" | jq -r '.[].name')
  app_type_name=$(curl -sL -A "$USER_AGENT" "$app_type" | jq -r '.[].name')
  echo -e "$info appName: $title"
  echo -e "$info Publisher: $developerName"
  echo -e "$info Author: $author"
  echo -e "$info Genre: $categoryName"
  echo -e "$info Type: $app_type_name"
  echo -e "$info Size: $size"
  echo -e "$info latestVersion: $version"
  echo -e "$info MODInfo: $mod"
  echo -e "$info starRating: ${rating_avg}★"
}

# method to generate expiration time encoded download url for LITEAPK.COM
genExpiryTimestampUrl() {
  # src: https://liteapks.com/wp-content/themes/new-theme-k/js/site.js?ver=2.2  # JavaScript generates token (CLIENT-SIDE)
  timestamp=$(date +%s)  # get current system time in seconds
  expiry=$((timestamp + 10800))  # adds 3 hours (10,800 seconds) in system time to create an token with 3H expiry time
  first_encode=$(echo -n "$expiry" | base64)  # prints int time w/o new line then converts it to a Base64 encoded string for Url compatibility
  token=$(echo -n "$first_encode" | base64 | sed 's/=/%3D/g')  # base64 generate twice equal sign due to twice base64 command. so, replace == with 3D3D (= is ASCII 61 → 0x3D in hex) using stream editor for Url encoding
  finalUrl="${version_download_link}?token=${token}"  # final download url pattern for LITEAPK.COM
  echo "$finalUrl"
}

liteapksVersionsUrl() {
  liteapksPostsAPI="https://liteapks.com/wp-json/v2/posts"
  versionsUrl="$liteapksPostsAPI/$postId"
  versionsJson=$(curl -sL -A "$USER_AGENT" "$versionsUrl")
  original_download_url=$(jq -r '.data.original_download_url' <<< "$versionsJson")
  name=$(jq -r '.data.name' <<< "$versionsJson")
  mapfile -t versions < <(jq -r '.data.versions.[].version' <<< "$versionsJson")
  version_download_types=($(jq -r '.data.versions.[].version_downloads.[].version_download_type' <<< "$versionsJson"))
  mapfile -t version_download_sizes < <(jq -r '.data.versions.[].version_downloads.[].version_download_size' <<< "$versionsJson")
  mapfile -t version_download_links < <(jq -r '.data.versions.[].version_downloads.[].version_download_link' <<< "$versionsJson")
  mapfile -t version_download_notes < <(jq -r '.data.versions.[].version_downloads.[].version_download_note' <<< "$versionsJson")
  echo -e "$info Get it On: ${Blue}$original_download_url${Reset}"
  declare -a versionsList
  for ((i=0; i<${#version_download_links[@]}; i++)); do
    versionsList+=("${versions[i]} | ${version_download_sizes[i]}")
  done
  buttons=("<Select>" "<Back>")
  if menu versionsList buttons; then
    version="$(cut -d' ' -f1 <<< "${versions[selected_option_idx]}" | cut -d'"' -f2)"
    version_download_type="${version_download_types[selected_option_idx]}"
    version_download_size="${version_download_sizes[selected_option_idx]}"
    version_download_link="${version_download_links[selected_option_idx]}"
    version_download_note="${version_download_notes[selected_option_idx]}"
    dlUrl=$(genExpiryTimestampUrl)
    echo -e "$info dlUrl: ${Blue}$dlUrl${Reset}"
    fileName="$name-${version_download_note}_$version.$version_download_type"
    filePath="$Download/$fileName"
    return
  else
    return 1
  fi
}

APIKey() {
  echo -e "${running} Creating VirusTotal API Key.."
  echo -e "$info sign up or sign in to VirusTotal Community > avatar menu > API Key > API KEY > Copy key to clipboard"
  VirusTotalMyApiKeyUrl="https://www.virustotal.com/gui/my-apikey"  # access your API key
  if [ $isAndroid == true ]; then termux-open-url "$VirusTotalMyApiKeyUrl"; elif [ $isMacOS == true ]; then open "$VirusTotalMyApiKeyUrl"; else xdg-open "$VirusTotalMyApiKeyUrl"; fi
  echo -n "KEY: "  # Display prompt
  # Read characters one by one
  while IFS= read -rsn 1 char; do
    # Handle Enter key (newline)
    if [[ "$char" == $'\0' || "$char" == $'\n' || "$char" == $'\r' ]]; then
      # Only break if input is not empty, input not start with space, input doesn't contain space & pat is valid
      if [[ -n "$input" && ! "$input" =~ ^[[:space:]] && ! "$input" =~ [[:space:]] ]]; then
        curl -fsL "https://www.virustotal.com/api/v3/users/${input}/overall_quotas" -H "x-apikey: ${input}" >/dev/null 2>&1
        if [ $? -eq 0 ]; then
          echo -e "\n$good ${Green}Successfully added your VirusTotal API Key!${Reset}"
          break
        else
          echo -ne "\r\033[K"  # Clear previous prompt line
          echo -e "$notice ${Yellow}Invalid API Key!${Reset}"  # Display messages if pat is not valid
          input=""  # Clear input variable's value
          echo -n "KEY: "  # Display prompt
        fi
      else
        continue
      fi
    fi
    # Handle backspace ($'\177')
    if [[ "$char" == $'\177' ]]; then
      if [ -n "$input" ]; then
        input="${input%?}"  # Remove last char from input & store in input
        echo -ne "\b \b"  # Move cursor back, print space, move cursor back again
      fi
      continue
    fi
    # Handle delete ($'\E[3~')
    # /bin/bash -c 'read -r -p "Type any ESC key: " input && printf "You Entered: %q\n" "$input"'  # q=safelyQuoted
    if [[ "$char" == $'\E' ]]; then
      read -rsn1 -t 0.1 seq1
      if [[ "$seq1" == '[' ]]; then
        read -rsn2 -t 0.1 seq2
        case "$seq2" in
          '3~')  # Delete key
            if [ -n "$input" ]; then
              input="${input%?}"
              echo -ne "\b \b"
            fi
            ;;
        esac
      fi
      continue
    fi
    # Only add printable characters (excluding control characters)
    if [[ "$char" =~ [[:print:]] ]]; then
      input+="$char"  # Add character to input
      echo -n "*"  # Display asterisk
    fi
  done
  config "VirusTotalAPIKey" "$input"
}

virustotalScanUrl() {
  # https://docs.virustotal.com/reference/scan-url
  # submit url for analysis
  analysis_id=$(curl -sL "https://www.virustotal.com/api/v3/urls" -H "x-apikey: $API_KEY" -H "Content-Type: application/x-www-form-urlencoded" --data-urlencode "url=$version_download_link" | jq -r '.data.id')
  # get analysis data
  if [ "$analysis_id" != "null" ]; then
    while true; do
      analysis_data=$(curl -sL "https://www.virustotal.com/api/v3/analyses/$analysis_id" -H "x-apikey: $API_KEY" | jq -r '.data.attributes')
      analysis_status=$(jq -r '.status' <<< "$analysis_data")
      if [ "$analysis_status" == "completed" ]; then
        break
      elif [ "$analysis_status" == "queued" ]; then
        sleep 5
      fi
    done
  fi
  # get analysis stats
  analysis_stats=$(jq -r '.stats' <<< "$analysis_data")
  malicious=$(jq -r '.malicious' <<< "$analysis_stats")
  suspicious=$(jq -r '.suspicious' <<< "$analysis_stats")
  if [ $malicious -ne 0 ] || [ $suspicious -ne 0 ]; then
    # get analysis results
    analysis_results=$(jq '.results | to_entries | map(select(.value.category == "malicious" or .value.category == "suspicious" or .value.result == "suspicious" or .value.result == "phishing")) | from_entries' <<< "$analysis_data")
    jq <<< "$analysis_results"
    buttons=("<Download anyway>" "<Got it>"); confirmPrompt "This app repored as malicious or suspicious by virustotal. Downloading this app may put your device at risk." "buttons" "1" && return 0 || return 1
  else
    return 0
  fi
}

dlOther() {
  while true; do
    if [ $isMacOS == true ]; then
      aria2c -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" --ca-certificate="/etc/ssl/cert.pem" "$dlUrl"
      exitStatus=$?
    else
      aria2c -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" "$dlUrl"
      exitStatus=$?
    fi
    echo
    [ $exitStatus -eq 0 ] && break || sleep 5
  done
}

LITEAPKSdl() {
  while true; do
    if [ $isMacOS == true ]; then
      aria2c -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" --referer="$link" --ca-certificate="/etc/ssl/cert.pem" "$dlUrl"
      exitStatus=$?
    else
      aria2c -x 16 -s 16 --continue=true --console-log-level=error --download-result=hide --summary-interval=0 -d "$Download" -o "$fileName" --header="Referer: $link" "$dlUrl"
      exitStatus=$?
    fi
    echo
    [ $exitStatus -eq 0 ] && break || sleep 5
  done
}

oSources() {
  selected_o_option=0
  other_options=(Codeberg IzzyOnDroid AppGallery SourceForge APKCombo Aptoide LITEAPKS)
  while true; do
    menu other_options bButtons "" "" $selected_o_option && selected_o_option="$selected_option_idx" || break
    case "${other_options[selected_o_option]}" in
      Codeberg)
        codebergWebSearch
        [ $? -ne 0 ] && continue

        curl -fsL "$codebergReposUrl/${full_name}/releases/latest" >/dev/null 2>&1
        if [ $? -ne 0 ]; then
          codebergReleases
          [ $? -ne 0 ] && continue
        else
          buttons=("<Latest>" "<Releases>"); confirmPrompt "Please Select release type" "buttons" && opt=Latest || opt=Releases
          if [ "$opt" == "Latest" ]; then
            codebergLatestReleases
            [ $? -ne 0 ] && continue
          else
            codebergReleases
            [ $? -ne 0 ] && continue
          fi
        fi
        dlOther
        if [ $? -eq 0 ]; then
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              [ $isAndroid == false ] && adbInstall "$filePath"
              [ $isAndroid == true ] && apkInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
      IzzyOnDroid)
        IzzyOnDroidSearch
        [ $? -ne 0 ] && continue
        dlOther
        if [ $? -eq 0 ]; then
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              [ $isAndroid == false ] && adbInstall "$filePath"
              [ $isAndroid == true ] && apkInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
      AppGallery)
        appdlMethods=(byAppName byAppId byPackageName)
        menu appdlMethods bButtons || continue
        case "${appdlMethods[selected_option_idx]}" in
          byAppName) clientSearch ;;
          byAppId) clientAppDetailById ;;
          byPackageName) clientAppDetailByPackage ;;
        esac
        [ $? -ne 0 ] && continue
        dlOther
        if [ $? -eq 0 ]; then
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              [ $isAndroid == false ] && adbInstall "$filePath"
              [ $isAndroid == true ] && apkInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
      SourceForge)
        sf
        [ $? -ne 0 ] && continue
        dlOther
        if [ $? -eq 0 ]; then
          ext="${fileName##*.}"
          if { [[ $isMacOS == true && ( ( "$ext" == "apk" && -n "$serial" ) || "$ext" == "dmg" || "$ext" == "pkg" ) ]]; } || { [[ $isFedora == true && ( ( "$ext" == "apk" && -n "$serial" ) || "$ext" == "rpm" ) ]]; } || { [ $isAndroid == true ] && [ "$ext" == "apk" ]; }; then
            confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              if [ $isAndroid == true ]; then
                apkInstall "$filePath"
              elif [ $isMacOS == true ]; then
                ([ "$ext" == "apk" ] && [ -n "$serial" ]) && adbInstall "$filePath"
                ([ "$ext" == "dmg" ] || [ "$ext" == "pkg" ]) && open "$filePath"
              else
                ([ "$ext" == "apk" ] && [ -n "$serial" ]) && adbInstall "$filePath"
                [ "$ext" == "rpm" ] && xdg-open "$filePath"
              fi
            fi
          fi
          echo; read -p "Press Enter to continue..."
          { [[ $isMacOS == true && ( "$ext" == "dmg" || "$ext" == "pkg" ) && $RmFileAfterInstallation == true ]]; } && rm -f "$filePath"
          ([ $isFedora == true ] && [ "$ext" == "rpm" ] && [ $RmFileAfterInstallation == true ]) && rm -f "$filePath"
        fi
        ;;
      APKCombo)
        APKComboSearch
        [ $? -ne 0 ] && continue
        dlOther
        if [ $? -eq 0 ]; then
          [ -f "$Download/${appName}_v$version-$arch.apks" ] && { apks2apk && sign "$Download/${appName}_v$version-$arch.apk"; }
          fileName="${appName}_v$version-$arch.apk"
          filePath="$Download/$fileName"
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            buttons=("<Yes>" "<No>"); confirmPrompt "Do you want to install $fileName" "buttons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              [ $isAndroid == false ] && adbInstall "$filePath"
              [ $isAndroid == true ] && apkInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
      Aptoide)
        aptoideSearch
        [ $? -ne 0 ] && continue

        aptoideListAppVersions
        [ $? -ne 0 ] && continue

        aptoideAppInfo
        [ $? -ne 0 ] && continue
        dlOther
        if [ $? -eq 0 ]; then
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
            if [ "$opt" == "Yes" ]; then
              [ $isAndroid == false ] && adbInstall "$filePath"
              [ $isAndroid == true ] && apkInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
      LITEAPKS)
        jq -e '.VirusTotalAPIKey != null' "$apkdlJson" >/dev/null 2>&1 && API_KEY="$(jq -r '.VirusTotalAPIKey' "$apkdlJson" 2>/dev/null)" || API_KEY=
        if [ -n "$API_KEY" ]; then
          liteapksSearch
          [ $? -ne 0 ] && continue

          liteapksAppDetails
          [ $? -ne 0 ] && continue

          liteapksVersionsUrl
          [ $? -ne 0 ] && continue

          virustotalScanUrl
          [ $? -ne 0 ] && continue

          LITEAPKSdl
          if [ $? -eq 0 ]; then
            if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
              confirmPrompt "Do you want to install $fileName" "ynButtons" && opt="Yes" || opt="No"
              if [ "$opt" == "Yes" ]; then
                [ $isAndroid == false ] && adbInstall "$filePath"
                [ $isAndroid == true ] && apkInstall "$filePath"
              fi
            fi
          fi
        else
          APIKey
        fi
        echo; read -p "Press Enter to continue..."
        ;;
      APKDONE)
        apkdoneSearch || continue
        apkdoneSpec || continue
        if dlAPKDONE; then
          dlOther
          if { [ $isAndroid == false ] && [ -n "$serial" ]; } || [ $isAndroid == true ]; then
            if confirmPrompt "Do you want to install $fileName" ynButtons; then
              [ $isAndroid == true ] && apkInstall "$filePath" || adbInstall "$filePath"
            fi
          fi
          echo; read -p "Press Enter to continue..."
        fi
        ;;
    esac
  done
}
#####################################################################################################################################################

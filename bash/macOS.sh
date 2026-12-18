#!/bin/bash

# Copyright (C) 2025, Arghyadeep Mondal <github.com/arghya339>

CreateAppIcon() {
  source="$apkdl/apkdl.png"
  [ ! -f "$source" ] && curl -L --progress-bar -C - -o "$source" "https://raw.githubusercontent.com/arghya339/apkdl/refs/heads/main/.Icon/apkdl.png"  # https://gitlab.com/AuroraOSS/AuroraStore/-/raw/master/app/src/main/res/mipmap-xxxhdpi/ic_launcher_round.png
  PointSizeNames=("16x16" "16x16@2x" "32x32" "32x32@2x" "128x128" "128x128@2x" "256x256" "256x256@2x" "512x512" "512x512@2x")
  PixelResolutions=("16" "32" "32" "64" "128" "256" "256" "512" "512" "1024")
  iconset="$apkdl/apkdl.iconset"
  mkdir -p $iconset
  for ((i=0; i<${#PointSizeNames[@]}; i++)); do
    [ ${PixelResolutions[i]} -eq 1024 ] && cp $source $iconset/icon_${PointSizeNames[i]}.png || sips -z ${PixelResolutions[i]} ${PixelResolutions[i]} $source --out $iconset/icon_${PointSizeNames[i]}.png
  done
  iconutil -c icns $iconset -o $apkdl/apkdl.icns && rm -rf $iconset
}
CreateScriptLaunchpadShortcuts() {
  shortcutLabel=${1}
  scriptPath=${2}
  Interactive=${3:-true}
  [ ! -f "$apkdl/apkdl.icns" ] && CreateAppIcon
  mkdir -p "/Applications/${shortcutLabel}.app/Contents/Resources"
  cp "$apkdl/apkdl.icns" "/Applications/${shortcutLabel}.app/Contents/Resources/apkdl.icns"
  mkdir -p "/Applications/${shortcutLabel}.app/Contents/MacOS"
  [ $Interactive == true ] && echo -e "#!/bin/bash\nosascript -e 'tell application \"Terminal\" to do script \"bash ${scriptPath}\"'\nosascript -e 'tell application \"System Events\" to set frontmost of process \"Terminal\" to true'" > "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher" || echo -e "#!/bin/bash\nexport PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"\nsource ${scriptPath}" > "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher"
  chmod +x "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher"
  cat > "/Applications/${shortcutLabel}.app/Contents/Info.plist" <<EOL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>launcher</string>
    <key>CFBundleIconFile</key>
    <string>apkdl</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
</dict>
</plist>
EOL
  touch /Applications/${shortcutLabel}.app
  killall Dock
}
[ ! -d "/Applications/apkdl.app/" ] && CreateScriptLaunchpadShortcuts "apkdl" "$HOME/.apkdl.sh"

[ -f "$apkdlJson" ] && AutoUpdatesDependencies=$(jq -r '.AutoUpdatesDependencies' "$apkdlJson" 2>/dev/null) || AutoUpdatesDependencies=true
[ $(uname -m) == "x86_64" ] && Arch=amd64 || Arch=arm64
USER_AGENT="Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/$crVersion Mobile Safari/537.36"

case "$(sw_vers --productVersion)" in
  27.*) codename="GoldenGate" ;;
  26.*) codename="Tahoe" ;;
  15.*) codename="Sequoia" ;;
  14.*) codename="Sonoma" ;;
  13.*) codename="Ventura" ;;
  12.*) codename="Monterey" ;;
  11.*) codename="BigSur" ;;
  10.15*) codename="Catalina" ;;
  10.14*) codename="Mojave" ;;
  10.13*) codename="HighSierra" ;;
  10.12*) codename="Sierra" ;;
  10.11*) codename="ElCapitan" ;;
  10.10*) codename="Yosemite" ;;
  10.9*) codename="Mavericks" ;;
  10.8*) codename="MountainLion" ;;
  10.7*) codename="Lion" ;;
  10.6*) codename="SnowLeopard" ;;
esac

installPkg() {
  fileName=$(basename $dlUrl)

  echo -e "$running Downloading $fileName from $dlUrl.."
  while true; do
    curl -L --progress-bar -C - -o $HOME/Downloads/$fileName $dlUrl && break || sleep 5
  done

  echo -e "$running Installing $fileName package.."
  sudo installer -pkg ~/Downloads/$fileName -target "/Volumes/Macintosh HD" -allowUntrusted &>/dev/null && { echo "success"; rm -f ~/Downloads/$fileName; } || echo "failure"
}

installPort() {
  ghRespJson=$(curl -sL https://api.github.com/repos/macports/macports-base/releases/latest)
  if jq --version &>/dev/null; then
    dlUrl=$(jq -r --arg ew "-$codename.pkg" '.assets[] | select(.name | endswith($ew)) | .browser_download_url' <<< "$ghRespJson")
  else
    dlUrl=$(grep -o '"browser_download_url": *"[^"]*"' <<< "$ghRespJson" | sed 's/.*"\(https[^"]*\)"/\1/' | grep -- "-${codename}.pkg$")
  fi
  installPkg
}

installBrew() {
  if [ $(uname -m) == "x86_64" ]; then
    dlUrl="https://github.com/Homebrew/brew/releases/download/6.0.22/Homebrew.pkg"; installPkg
  else
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
}

portUpdate() {
  if grep -q "^$1" <<< "$outdatedPorts"; then
    echo -e "$running Upgrading $1 ports"
    sudo port -N upgrade $1 &>/dev/null
  fi
}

portInstall() {
  if grep -q "$1" <<< "$installedPorts"; then
    portUpdate "$1"
  else
    echo -e "$running Installing $1 ports.."
    sudo port -N install $1 &>/dev/null
  fi
}

portUninstall() {
  installedPorts=$(port installed)
  if grep -q "$1" <<< "$installedPorts"; then
    echo -e "$running Uninstalling $1 ports.."
    sudo port -N uninstall $1
  fi
}

brewUpdate() {
  formulae=$1
  if echo "$outdatedFormulae" | grep -q "^$formulae" 2>/dev/null; then
    echo -e "$running Upgrading $formulae formulae.."
    brew upgrade "$formulae" > /dev/null 2>&1
  fi
}

brewInstall() {
  formulae=$1
  if echo "$formulaeList" | grep -q "$formulae" 2>/dev/null; then
    brewUpdate "$formulae"
  else
    echo -e "$running Installing $formulae formulae.."
    brew install "$formulae" > /dev/null 2>&1
  fi
}

brewUninstall() {
  formulaeList=$(brew list 2>/dev/null)
  formulae=$1
  if echo "$formulaeList" | grep -q "$formulae" 2>/dev/null; then
    echo -e "$running Uninstalling $formulae formulae.."
    brew uninstall "$formulae" > /dev/null 2>&1
  fi
}

pkgUninstall() { grep -qE '^(ca-certificates|android-platform-tools|android-commandlinetools)$' <<< "$1" && brewUninstall "$1" || portUninstall "$1"; }

dependencies() {
  port version &>/dev/null && sudo port selfupdate &>/dev/null || installPort
  installedPorts=$(port installed 2>/dev/null); outdatedPorts=$(port outdated 2>/dev/null)
  brew --version &>/dev/null && brew update &>/dev/null || installBrew
  formulaeList=$(brew list 2>/dev/null); outdatedFormulae=$(brew outdated 2>/dev/null)

  portInstall "bash"  # bash update
  portInstall "grep"  # grep update
  curlV=$(curl -V | head -1 | awk '{print $2}')
  if [ $(cut -d. -f1 <<< $curlV) -lt 8 ] || [ $(cut -d. -f2 <<< $curlV) -lt 19 ]; then
    portInstall "curl"
    grep -qF 'export PATH="/opt/local/bin:$PATH"' ~/.zshrc || echo 'export PATH="/opt/local/bin:$PATH"' >> ~/.zshrc
  fi
  portInstall "aria2"  # aria2 install/update
  brewInstall "ca-certificate"  # ca-certificate update
  portInstall "jq"  # jq install/update
  [ $(uname -m) == "x86_64" ] && portInstall "pv" || pkgInstall "pv"  # brew porvide newer version of pv than port
  portInstall "pup"
  if [ "$(pup --version 2>/dev/null)" != "0.4.0" ]; then
    portInstall "go"
    echo -e "$running Installing pup utility.."
    go install github.com/ericchiang/pup@latest &>/dev/null
    sudo cp ~/go/bin/pup /usr/local/bin/pup
  fi
  [ $(uname -m) == "x86_64" ] && portInstall "protobuf" || brewInstall "protobuf"  # protoc install/update
  brewInstall "android-platform-tools"  # android-platform-tools install/update
  jdk=$(port search -q openjdk | grep -E "^openjdk[0-9]+$" | tail -1)
  jv="${jdk#openjdk}"
  portInstall "$jdk"  # java install/update
  line="export JAVA_HOME=\"$(/usr/libexec/java_home -v $jv)\""; grep -qF "$line" ~/.zshrc 2>/dev/null || echo "$line" >> ~/.zshrc
  brewInstall "android-commandlinetools"
  aapt2=(/usr/local/share/android-commandlinetools/build-tools/*/aapt2) && aapt2="${aapt2[-1]}"
  if [ ! -f $aapt2 ]; then
    yes | /usr/local/bin/sdkmanager --licenses
    /usr/local/bin/sdkmanager $(/usr/local/bin/sdkmanager --list | grep "^  build-tools;" | awk '{print $1}' | tail -1)
  fi

  # https://github.com/aria2/aria2/issues/1920
  aria2Executing=$(aria2c -q -d "$HOME" -o aria2Executing -U "User-Agent: $USER_AGENT" --header="Referer: https://one.one.one.one/" --ca-certificate="/etc/ssl/cert.pem" --async-dns=true --async-dns-server="$cloudflareIP" "https://one.one.one.one/")
  if echo "$aria2Executing" | grep -q "--async-dns=true" 2>/dev/null; then
    curl -L --progress-bar -C - -o $HOME/Downloads/aria2c-macos-$Arch.tar https://github.com/tofuliang/aria2/releases/download/20240919/aria2c-macos-$Arch.tar
    pv "$HOME/Downloads/aria2c-macos-$Arch.tar" | tar -xf - -C "$HOME/Downloads" && rm -f "$HOME/Downloads/aria2c-macos-$Arch.tar"
    sudo mv $HOME/Downloads/aria2c /usr/local/bin/aria2c
    if aria2c -v &>/dev/null; then
      aria2c -v | head -1 | awk '{print $3}'
    else
      sudo xattr -d com.apple.quarantine /usr/local/bin/aria2c && aria2c -v | head -1 | awk '{print $3}'
    fi
  fi
  rm -f ~/aria2Executing
}
[ "$AutoUpdatesDependencies" == true ] && checkInternet && dependencies

aapt2=(/usr/local/share/android-commandlinetools/build-tools/*/aapt2) && aapt2="${aapt2[-1]}"
apksigner=("/usr/local/share/android-commandlinetools/build-tools/"*/apksigner) && apksigner="${apksigner[-1]}"
keytool="/opt/local/Library/Java/JavaVirtualMachines/jdk-$jv-macports.jdk/Contents/Home/bin/keytool"

getSerial() {
  deviceCount=$(adb devices | grep -c "device$")
  if [ $deviceCount -eq 0 ]; then
    serial=
  elif [ $deviceCount -eq 1 ]; then
    serial=$(adb devices | grep "device$" | awk '{print $1}')
  elif [ $deviceCount -gt 1 ]; then
    serials=($(adb devices | grep "device$" | awk '{print $1}'))
    devices=()
    for i in "${!serials[@]}"; do
      serial="${serials[i]}"
      model=$(adb -s $serial shell getprop ro.product.model)
      devices+=("$model ($serial)")
    done
    menu devices bButtons && serial="${serials[selected_option_idx]}"
  fi
  [ $deviceCount -gt 0 ] && echo -e "$info serial: $serial"
}; getSerial

adb -s $serial shell 'su -c "id"' &>/dev/null && su=true || su=false

if [ -n "$serial" ]; then
  cpuAbi=$(adb -s $serial shell getprop ro.product.cpu.abi)
  locale=$(adb -s $serial shell getprop persist.sys.locale | cut -d'-' -f1)
  [ -z $locale ] && locale=$(adb -s $serial shell getprop ro.product.locale | cut -d'-' -f1)
  density=$(adb -s $serial shell getprop ro.sf.lcd_density)
  config "ABI" "$cpuAbi"
  config "LOCALE" "$locale"
  config "DENSITY" "$density"
fi

#!/usr/bin/env bash
# Fundo "vidro" da tela de apps (Windows 2x), gerado a partir do papel de parede atual.
#   launchpad-bg.sh          gera uma vez
#   launchpad-bg.sh --watch  gera e continua vigiando trocas de papel de parede e de modo claro/escuro
set -uo pipefail

apply() {
  local theme css key uri img
  theme=$(gsettings get org.gnome.shell.extensions.user-theme name 2>/dev/null | tr -d "'")
  css="$HOME/.themes/$theme/gnome-shell/gnome-shell.css"
  [[ -n $theme && -f $css ]] || return 0

  if [[ $(gsettings get org.gnome.desktop.interface color-scheme) == "'prefer-dark'" ]]
  then key=picture-uri-dark; else key=picture-uri; fi
  uri=$(gsettings get org.gnome.desktop.background "$key" | tr -d "'")
  img=${uri#file://}; img=$(printf '%b' "${img//%/\\x}")   # tira file:// e decodifica %20 etc.

  # papel de parede dinâmico (.xml): escuro usa a última imagem (noite), claro a primeira
  # shortcut: não acompanha a troca por hora do dia; só muda quando o papel ou o modo muda
  if [[ $img == *.xml ]]; then
    if [[ $key == picture-uri-dark ]]; then img=$(grep -o '<file>[^<]*' "$img" | tail -1)
    else img=$(grep -o '<file>[^<]*' "$img" | head -1); fi
    img=${img#<file>}
  fi
  [[ -f $img ]] || return 0

  # bem borrado, cores vivas e escurecido, como o "vibrancy" do macOS no modo escuro
  convert "$img" -resize 960x540^ -gravity center -extent 960x540 -blur 0x25 \
    -modulate 85,150 -fill black -colorize 25% -resize 1920x1080 \
    "$(dirname "$css")/assets/launchpad.jpg" || return 0
  grep -q "mac-ui: Launchpad" "$css" || printf '\n/* mac-ui: Launchpad */\n#overviewGroup { background-image: url("assets/launchpad.jpg"); background-size: cover; }\n' >>"$css"

  # recarrega o tema da barra do topo para o GNOME ler a imagem nova
  gsettings set org.gnome.shell.extensions.user-theme name ''
  gsettings set org.gnome.shell.extensions.user-theme name "$theme"
}

apply
[[ ${1:-} == --watch ]] || exit 0

# trocar o papel muda picture-uri e picture-uri-dark juntos: espera 1s sem eventos antes de gerar
{ gsettings monitor org.gnome.desktop.background &
  gsettings monitor org.gnome.desktop.interface color-scheme; } |
while read -r _; do
  while read -r -t 1 _; do :; done
  apply
done

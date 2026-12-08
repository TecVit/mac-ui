#!/usr/bin/env bash
# Instalador gráfico: deixa o Ubuntu (GNOME) com visual de macOS usando os temas WhiteSur.
# Pode rodar de novo quantas vezes quiser: pula o que já foi baixado.
set -uo pipefail

TITLE="Visual Mac para Ubuntu"
SRC="$HOME/.local/src/mac-ui"   # onde ficam os repositórios clonados
BG="$HOME/.local/share/backgrounds/WhiteSur"
LOG="$HOME/.local/src/mac-ui.log"
HERE="$(cd "$(dirname "$0")" && pwd)"   # pasta do mac-ui (assets e apple-logos.sh)
mkdir -p "$SRC" "$BG"
: >"$LOG"

z() { zenity --title="$TITLE" --width=480 "$@"; }
clone() { # reaproveita ~/WhiteSur-* se você já baixou antes
  [[ -d $SRC/$1 ]] && return
  if [[ -d $HOME/$1 ]]; then ln -s "$HOME/$1" "$SRC/$1"
  else git clone --depth=1 "https://github.com/vinceliuice/$1.git" "$SRC/$1"; fi
}

# Senha pedida numa janela, não no terminal.
ASKPASS=$(mktemp); trap 'rm -f "$ASKPASS"' EXIT
printf '#!/bin/sh\nzenity --password --title="%s"\n' "$TITLE" >"$ASKPASS"; chmod +x "$ASKPASS"
export SUDO_ASKPASS=$ASKPASS

# ---------- 1. Boas-vindas ----------
z --question --ok-label="Avançar" --cancel-label="Cancelar" \
  --text="Este assistente vai deixar seu Ubuntu com visual de Mac:\n\n• tema, ícones e cursor do macOS\n• dock embaixo e botões das janelas à esquerda\n• maçã no canto da tela e fonte parecida com a do Mac\n• papel de parede e tela de login do macOS\n\nVocê poderá escolher as opções a seguir." || exit 0

# ---------- 2. Tema ----------
MODE=$(z --list --radiolist --height=220 --text="Escolha o tema:" \
  --column="" --column="Tema" TRUE Escuro FALSE Claro) || exit 0
if [[ $MODE == Escuro ]]; then V=Dark; v=dark; SCHEME=prefer-dark; else V=Light; v=light; SCHEME=default; fi

# ---------- 3. Papel de parede ----------
clone WhiteSur-wallpapers >>"$LOG" 2>&1 | z --progress --pulsate --auto-close --no-cancel --text="Baixando papéis de parede..."
mapfile -t WALLS < <(ls "$SRC/WhiteSur-wallpapers/2k" 2>/dev/null)
[[ ${#WALLS[@]} -gt 0 ]] || { z --error --text="Não consegui baixar os papéis de parede. Verifique a internet.\n\nDetalhes: $LOG"; exit 1; }
rows=(TRUE "Dinâmico (muda com a hora do dia)"); for w in "${WALLS[@]}"; do rows+=(FALSE "$w"); done
WALL=$(z --list --radiolist --height=420 --text="Escolha o papel de parede:" \
  --column="" --column="Papel de parede" "${rows[@]}") || exit 0

# ---------- 4. Extras (um por vez, com explicação e risco) ----------
EXTRAS="|gdm|"   # tela de login vem sempre
NAMES=""
offer() { # offer id "nome" "o que faz" "risco"
  if z --question --width=560 --ok-label="Sim, quero" --cancel-label="Não, pular" \
     --text="<b><big>$2</big></b>\n\n<b>O que faz:</b>\n$3\n\n<b>Risco:</b>\n$4"; then
    EXTRAS+="$1|"; NAMES+="\n   – $2"
  fi
}
offer gtk4 "Tema nos apps novos do GNOME (GTK4)" \
  "Apps mais novos, como Configurações, Arquivos e Calculadora, também ficam com o visual WhiteSur, em vez de só o tema padrão deles." \
  "Baixo. Em algum app GTK4 um botão ou cor pode ficar estranho. Para desfazer, apague a pasta ~/.config/gtk-4.0."
offer firefox "Firefox com visual de Safari" \
  "Muda as abas e a barra de endereço do Firefox para ficarem parecidas com as do Safari." \
  "Baixo. Uma atualização do Firefox pode desalinhar algo até você rodar este instalador de novo. Depois de instalar, ainda é preciso arrastar o botão '+' para a barra do topo, em Personalizar."
offer boot "Maçã no boot e na tela de login" \
  "Troca o logo do Ubuntu e do fabricante do PC pela maçã branca na tela que aparece ao ligar o computador, e coloca a maçã embaixo da tela de login." \
  "Baixo. Mexe no tema da inicialização (Plymouth), sem apagar nada do Ubuntu. Para desfazer: sudo $HERE/apple-logos.sh --revert"
offer spot "Busca estilo Spotlight (Ulauncher)" \
  "Abre uma caixa de busca com Ctrl+Espaço para achar apps e arquivos, como o Spotlight do Mac." \
  "Médio. Adiciona um repositório de terceiros (PPA) ao sistema e fica rodando em segundo plano. Ctrl+Espaço pode entrar em conflito com a troca de layout do teclado."
has() { [[ $EXTRAS == *"|$1|"* ]]; }

# ---------- 5. Confirmação ----------
z --question --ok-label="Instalar" --cancel-label="Cancelar" \
  --text="Pronto para instalar:\n\n• Tema: $MODE\n• Papel de parede: $WALL\n• Tela de login de Mac\n• Extras:${NAMES:- nenhum}\n\nSua senha será pedida para instalar pacotes." || exit 0
sudo -A -v || { z --error --text="Senha incorreta ou cancelada."; exit 1; }

# ---------- 6. Instalação ----------
install_all() {
  set -e
  echo 5;  echo "# Instalando pacotes necessários..."
  # sassc e libxml2-utils: o instalador do tema pediria a senha no terminal se faltassem
  sudo -A apt-get install -y git gnome-tweaks gnome-shell-extension-manager gnome-shell-extensions sassc libxml2-utils curl fonts-inter imagemagick
  if has spot; then
    echo 15; echo "# Instalando Ulauncher..."
    sudo -A add-apt-repository -y ppa:agornostal/ulauncher
    sudo -A apt-get install -y ulauncher
  fi

  echo 25; echo "# Instalando tema..."
  clone WhiteSur-gtk-theme
  "$SRC/WhiteSur-gtk-theme/install.sh"
  if has gtk4; then "$SRC/WhiteSur-gtk-theme/install.sh" -l -c "$v"; fi

  echo 45; echo "# Instalando ícones..."
  clone WhiteSur-icon-theme; "$SRC/WhiteSur-icon-theme/install.sh"

  echo 60; echo "# Instalando cursor..."
  clone WhiteSur-cursors; (cd "$SRC/WhiteSur-cursors" && ./install.sh)

  echo 70; echo "# Aplicando tema, ícones e cursor..."
  gsettings set org.gnome.desktop.interface gtk-theme "WhiteSur-$V"
  gsettings set org.gnome.desktop.interface icon-theme "WhiteSur-$v"
  gsettings set org.gnome.desktop.interface cursor-theme WhiteSur-cursors
  gsettings set org.gnome.desktop.interface color-scheme "$SCHEME"

  echo 72; echo "# Aplicando fonte..."
  gsettings set org.gnome.desktop.interface font-name 'Inter 11'
  gsettings set org.gnome.desktop.interface document-font-name 'Inter 11'
  gsettings set org.gnome.desktop.wm.preferences titlebar-font 'Inter Bold 11'

  echo 75; echo "# Ajustando dock e botões..."
  gsettings set org.gnome.shell.extensions.dash-to-dock dock-position BOTTOM
  gsettings set org.gnome.shell.extensions.dash-to-dock extend-height false
  gsettings set org.gnome.desktop.wm.preferences button-layout 'close,minimize,maximize:'

  echo 80; echo "# Aplicando papel de parede..."
  if [[ $WALL == Dinâmico* ]]; then
    [[ -f $BG/WhiteSur-timed.xml ]] || (cd "$SRC/WhiteSur-wallpapers" && ./install-gnome-backgrounds.sh)
    uri="file://$BG/WhiteSur-timed.xml"
  else
    cp "$SRC/WhiteSur-wallpapers/2k/$WALL" "$BG/"
    uri="file://$BG/$WALL"
  fi
  gsettings set org.gnome.desktop.background picture-uri "$uri"
  gsettings set org.gnome.desktop.background picture-uri-dark "$uri"

  echo 82; echo "# Preparando fundo estilo Launchpad..."
  # a tela de apps (Windows 2x) ganha o papel de parede em vidro e acompanha as trocas dele
  mkdir -p "$HOME/.local/bin" "$HOME/.config/autostart"
  install -m 755 "$HERE/launchpad-bg.sh" "$HOME/.local/bin/mac-ui-launchpad"
  printf '[Desktop Entry]\nType=Application\nName=mac-ui Launchpad\nExec=%s --watch\nNoDisplay=true\n' \
    "$HOME/.local/bin/mac-ui-launchpad" >"$HOME/.config/autostart/mac-ui-launchpad.desktop"

  if has firefox; then echo 85; echo "# Aplicando tema do Firefox..."; "$SRC/WhiteSur-gtk-theme/tweaks.sh" -f; fi
  if has boot; then echo 88; echo "# Colocando a maçã no boot..."; sudo -A "$HERE/apple-logos.sh"; fi
  if has gdm; then echo 90; echo "# Aplicando tela de login..."; sudo -A "$SRC/WhiteSur-gtk-theme/tweaks.sh" -g; fi

  echo 93; echo "# Instalando a maçã no canto (Logo Menu)..."
  local shell_ver url lm=logomenu@aryan_k
  shell_ver=$(gnome-shell --version | grep -oE '[0-9]+' | head -1)
  url=$(curl -fsS "https://extensions.gnome.org/extension-info/?uuid=$lm&shell_version=$shell_ver" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["download_url"])')
  curl -fsSL -o "$SRC/logomenu.zip" "https://extensions.gnome.org$url"
  gnome-extensions install --force "$SRC/logomenu.zip"
  # ícone 0 = start-here-symbolic, que no tema de ícones WhiteSur é a maçã
  gsettings --schemadir "$HOME/.local/share/gnome-shell/extensions/$lm/schemas" \
    set org.gnome.shell.extensions.logo-menu menu-button-icon-image 0

  echo 95; echo "# Ativando tema da barra do topo..."
  # extensão recém-instalada só é reconhecida depois de reiniciar o GNOME
  if gnome-extensions enable user-theme@gnome-shell-extensions.gcampax.github.com; then
    gsettings set org.gnome.shell.extensions.user-theme name ''   # força recarregar o tema
    gsettings set org.gnome.shell.extensions.user-theme name "WhiteSur-$V"
  else
    touch "$SRC/.shell-pending"
  fi
  gnome-extensions enable "$lm" || touch "$SRC/.shell-pending"

  # o tema da barra já está definido: gera o fundo e deixa o vigia rodando (sem prender a barra de progresso)
  pkill -f "[m]ac-ui-launchpad --watch" || true
  setsid -f "$HOME/.local/bin/mac-ui-launchpad" --watch >/dev/null 2>&1
  echo 100; echo "# Concluído!"
}

rm -f "$SRC/.shell-pending"
# Só as linhas de progresso (número / "# texto") vão para a janela; o resto vai para o log.
install_all 2> >(cat >>"$LOG") | tee -a "$LOG" | grep --line-buffered -E '^([0-9]+|# .*)$' \
  | z --progress --auto-close --no-cancel --text="Iniciando..." --percentage=0
if [[ ${PIPESTATUS[0]} -ne 0 ]]; then
  z --error --text="Algo deu errado na instalação.\n\nDetalhes em:\n$LOG"; exit 1
fi

# ---------- 7. Final ----------
msg="Tudo pronto! Seu Ubuntu agora está com visual de Mac."
has firefox && msg+="\n\n• Firefox: feche e abra; em Personalizar, arraste o botão '+' para a barra do topo."
has gdm && msg+="\n\n• Para desfazer a tela de login:\n  sudo $SRC/WhiteSur-gtk-theme/tweaks.sh -g -r"
has boot && msg+="\n\n• Reinicie o PC para ver a maçã no boot. Para desfazer:\n  sudo $HERE/apple-logos.sh --revert"
has spot && msg+="\n\n• Abra o Ulauncher uma vez pelo menu; depois use Ctrl+Espaço."
[[ -f $SRC/.shell-pending ]] && msg+="\n\n• Barra do topo e maçã no canto: aperte Alt+F2, digite r, Enter, e rode este instalador de novo."
msg+="\n\nExtras opcionais no Extension Manager: Blur my Shell e Compiz alike magic lamp effect."
z --info --text="$msg"

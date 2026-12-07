#!/bin/bash
tela=$(xrandr | awk '/ connected/ {print $1; exit}')

if xrandr | grep -q "current 3840 x 2160"; then
    xrandr --output "$tela" --mode 2560x1440
else
    xrandr --output "$tela" --mode 3840x2160 --rate 60
fi

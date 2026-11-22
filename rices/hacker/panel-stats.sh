#!/usr/bin/env bash
# Rice hacker — CPU / RAM / IP pour la barre (plugin genmon)
read -r _ a b c d _ < /proc/stat; sleep 0.5; read -r _ e f g h _ < /proc/stat
cpu=$(( (100*((e+f+g)-(a+b+c))) / ((e+f+g+h)-(a+b+c+d)+1) ))
ram=$(free | awk '/Mem:/{printf "%d", $3*100/$2}')
ip=$(hostname -I | awk '{print $1}')
echo "<txt><span foreground='#39ff14'>  ${cpu}%</span>   <span foreground='#00e5ff'>  ${ram}%</span>   <span foreground='#c77dff'>󰩟 ${ip}</span>  </txt>"
echo "<tool>CPU ${cpu}% · RAM ${ram}% · IP ${ip}</tool>"

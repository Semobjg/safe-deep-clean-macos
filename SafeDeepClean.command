#!/bin/zsh
# SafeDeepClean: macOS cache inspector. It never deletes protected folders.
setopt no_unset

typeset -a targets labels notes chosen
typeset -i n=0
targets=() labels=() notes=()
add_target() {
  [[ -e "$1" ]] || return
  targets+=("$1"); labels+=("$2"); notes+=("$3")
}
human_kb() {
  awk -v k="$1" 'BEGIN { if(k >= 1048576) printf "%.1f GB", k/1048576; else if(k >= 1024) printf "%.1f MB", k/1024; else printf "%d KB", k }'
}
folder_kb() { du -sk "$1" 2>/dev/null | awk '{print $1+0}'; }

clear
print -P "%F{cyan}SafeDeepClean — 安全深度清理%f"
print "仅扫描可再生成的缓存和日志；文稿、照片、下载、云盘、应用支持、开发项目与系统文件均受保护。"
print ""

# Each candidate is an individual cache/log subfolder, so clearing remains granular.
for base in "$HOME/Library/Caches" "$HOME/Library/Logs"; do
  [[ -d "$base" ]] || continue
  for candidate in "$base"/*(N); do
    [[ -e "$candidate" ]] || continue
    add_target "$candidate" "${candidate:t}" "${base#$HOME/}/ 中的可再生成缓存或日志"
  done
done
[[ -e "$HOME/Library/Safari/LocalStorage" ]] && add_target "$HOME/Library/Safari/LocalStorage" "Safari 网站本地缓存" "可能需要重新登录个别网站"

print -P "%F{yellow}受保护的大型位置（仅供查看，不会删除）%f"
for protected in "$HOME/Documents" "$HOME/Desktop" "$HOME/Downloads" "$HOME/Pictures" "$HOME/Movies" "$HOME/Music" "$HOME/Library/Application Support" "$HOME/Library/CloudStorage" "$HOME/Library/Developer"; do
  [[ -e "$protected" ]] || continue
  size=$(folder_kb "$protected")
  print "  🔒 ${protected#$HOME/}: $(human_kb "$size")"
done

print ""
print -P "%F{green}可安全移入废纸篓的项目%f"
if (( ${#targets} == 0 )); then
  print "  没有发现可清理的缓存或日志。"
  exit 0
fi
for i in {1..${#targets}}; do
  size=$(folder_kb "${targets[$i]}")
  print "  [$i] $(human_kb "$size")  ${labels[$i]}"
  print "      ${notes[$i]}"
done
print ""
print -n "输入要移入废纸篓的编号（以空格分隔；直接回车取消）: "
read -r answer
[[ -n "${answer:-}" ]] || { print "未作任何更改。"; exit 0; }

for i in ${(z)answer}; do
  [[ "$i" == <-> && "$i" -ge 1 && "$i" -le ${#targets} ]] || { print "编号 $i 无效，已跳过。"; continue; }
  chosen+=("$i")
done
(( ${#chosen} > 0 )) || { print "未选择有效项目，未作任何更改。"; exit 0; }
print -n "确认把所选 ${#chosen} 项移入废纸篓？输入 YES 继续: "
read -r confirm
[[ "$confirm" == "YES" ]] || { print "已取消，未作任何更改。"; exit 0; }

for i in $chosen; do
  # Finder deletion puts the item in Trash; it is not a permanent erase.
  escaped=${targets[$i]//\\/\\\\}; escaped=${escaped//\"/\\\"}
  if osascript -e "tell application \"Finder\" to delete POSIX file \"$escaped\"" >/dev/null 2>&1; then
    print "已移入废纸篓：${labels[$i]}"
  else
    print "无法处理：${labels[$i]}（可能正在使用或需要权限）"
  fi
done
print "完成。内容仍可从废纸篓恢复；清空废纸篓后才会永久释放空间。"

#!/usr/bin/env bash
# 서버에 설치된 nginx(호스트 nginx)에 https://joostlean.is-a.dev/devmozip 경로를 연결한다.
#
#   bash deploy/setup-host.sh      # root 로, 첫 배포를 마친 뒤 한 번 실행한다. 다시 실행해도 된다
#
# 도메인의 443 server 블록과 인증서는 이미 있어야 한다. 그 블록에 include 한 줄만 추가하므로 루트(/)의 기존 페이지는 바뀌지 않는다.
# 바꾸기 전 파일은 /root/devmozip-nginx-backup-<시각> 에 두고, 도중에 실패하면 모두 되돌린다.
set -euo pipefail
DOMAIN=joostlean.is-a.dev
PORT=3002                                             # 팀 nginx. .env 의 TEAM_PORT 와 같아야 한다
HEALTH=/devmozip/api/health
SNIPPET=/etc/nginx/snippets/devmozip.conf
REAL_IP=/etc/nginx/conf.d/cloudflare-realip.conf

log() { printf '[setup-host] %s\n' "$*"; }
fail() { log "$*" >&2; exit 1; }

# ---- 1) 확인. 여기까지는 아무것도 바꾸지 않는다 ----
[ "$(id -u)" = 0 ] || fail "root 로 실행해 주세요."
for tool in nginx python3 curl; do
  command -v "$tool" >/dev/null || fail "$tool 이(가) 없습니다. nginx 가 Docker 로 실행 중이면 이 스크립트를 쓸 수 없습니다."
done
curl -fs -o /dev/null -m 10 "http://127.0.0.1:$PORT$HEALTH" \
  || fail "http://127.0.0.1:$PORT$HEALTH 가 응답하지 않습니다. 첫 배포를 먼저 마쳐 주세요 (bash deploy/blue-green.sh status)."
nginx -t 2>/dev/null || fail "현재 nginx 설정에 이미 오류가 있습니다. nginx -t 로 확인해 주세요."

WORK=$(mktemp -d)
CHANGED=()          # 이번 실행이 바꾼 파일
APPLIED=0
BACKUP=/root/devmozip-nginx-backup-$(date +%Y%m%d-%H%M%S)

finish() {
  local code=$? file
  if [ "$APPLIED" = 0 ] && [ "${#CHANGED[@]}" -gt 0 ]; then
    for file in "${CHANGED[@]}"; do
      if [ -e "$BACKUP$file" ]; then cat "$BACKUP$file" > "$file"; else rm -f "$file"; fi
    done
    log "실패해서 바꾼 파일을 모두 되돌렸습니다." >&2
    if nginx -t 2>/dev/null; then systemctl reload nginx || true; fi
  fi
  rm -rf "$WORK"
  exit "$code"
}
trap finish EXIT

# 이 도메인의 443 server 블록을 찾아 server_name 다음 줄에 include 를 넣은 내용을 $WORK/site 에 만든다.
# 고칠 파일의 경로를 출력한다. 이미 들어 있으면 아무것도 출력하지 않는다
SITE=$(python3 - "$DOMAIN" "$SNIPPET" "$WORK/site" <<'PY'
import os
import re
import subprocess
import sys

domain, snippet, output = sys.argv[1:]


def server_blocks(text):
    """server { } 블록마다 바로 아래 지시문을 (단어 목록, 끝 위치)로 모은다. 주석과 따옴표를 구분한다."""
    blocks, stack, words, i = [], [], [], 0
    while i < len(text):
        c = text[i]
        if c.isspace():
            i += 1
        elif c == '#':
            end = text.find('\n', i)
            i = len(text) if end < 0 else end
        elif c == '{':
            block = [] if words == ['server'] else None
            if block is not None:
                blocks.append(block)
            stack.append(block)
            words, i = [], i + 1
        elif c == '}':
            if stack:
                stack.pop()
            words, i = [], i + 1
        elif c == ';':
            if words and stack and stack[-1] is not None:
                stack[-1].append((words, i + 1))
            words, i = [], i + 1
        elif c in '"\'':
            end = i + 1
            while end < len(text) and text[end] != c:
                end += 2 if text[end] == '\\' else 1
            words.append(text[i + 1:end])
            i = end + 1
        else:
            end = i
            while end < len(text) and not text[end].isspace() and text[end] != ';':
                if text[end] == '{' and text[end - 1] != '$':      # ${변수} 의 괄호는 단어의 일부다
                    break
                end += 1
            words.append(text[i:end])
            i = end
    return blocks


dump = subprocess.run(['nginx', '-T'], capture_output=True).stdout.decode('latin-1')
paths = {os.path.realpath(p) for p in re.findall(r'^# configuration file (.+):$', dump, re.M)}
found = []
for path in sorted(paths):
    with open(path, encoding='latin-1', newline='') as file:      # 바이트를 그대로 보존한다
        text = file.read()
    for block in server_blocks(text):
        listens = any(w[0] == 'listen' and len(w) > 1 and re.search(r'(^|:)443$', w[1]) for w, _ in block)
        names = [end for w, end in block if w[0] == 'server_name' and domain in w[1:]]
        if listens and names:
            found.append((path, text, names[0], any(w == ['include', snippet] for w, _ in block)))

if len(found) != 1:
    where = ', '.join(path for path, *_ in found) or '없음'
    sys.exit(f'[setup-host] {domain} 의 443 server 블록이 {len(found)}개입니다({where}). 하나일 때만 자동으로 고칩니다.\n'
             f'[setup-host] 아무것도 바꾸지 않았습니다.')
path, text, position, included = found[0]
if not included:
    line = text[text.rfind('\n', 0, position) + 1:position]
    indent = line[:len(line) - len(line.lstrip())]
    rest = re.match(r'[ \t]*(#[^\r\n]*)?(?=\r?\n)', text[position:])      # 줄 끝 주석은 원래 줄에 남긴다
    position += rest.end() if rest else 0
    with open(output, 'w', encoding='latin-1', newline='') as file:
        file.write(f'{text[:position]}\n{indent}include {snippet};{text[position:]}')
    print(path)
PY
)

# 도메인이 Cloudflare 를 거치므로 실제 접속 IP 를 복원한다. 없으면 비밀번호 재설정의 IP 제한을 여러 사용자가 함께 쓰게 된다.
# CF-Connecting-IP 는 Cloudflare 주소에서 온 요청일 때만 믿는다. 이미 다른 설정이 있으면 건드리지 않는다
if nginx -T 2>/dev/null | grep -E '^\s*real_ip_header\s' >/dev/null; then
  log "실제 접속 IP 설정(real_ip_header)이 이미 있어 그대로 씁니다."
else
  curl -fsS -m 15 https://www.cloudflare.com/ips-v4 > "$WORK/ips" || fail "Cloudflare 주소 목록을 받지 못했습니다."
  echo >> "$WORK/ips"
  curl -fsS -m 15 https://www.cloudflare.com/ips-v6 >> "$WORK/ips" || fail "Cloudflare 주소 목록을 받지 못했습니다."
  python3 - "$WORK/ips" > "$WORK/realip" <<'PY' || fail "Cloudflare 주소 목록의 형식이 예상과 다릅니다."
import ipaddress
import sys

networks = [ipaddress.ip_network(line) for line in open(sys.argv[1]).read().split()]
if {network.version for network in networks} != {4, 6}:
    sys.exit(1)
print('# deploy/setup-host.sh 가 쓴다. https://www.cloudflare.com/ips/')
for network in networks:
    print(f'set_real_ip_from {network};')
print('real_ip_header CF-Connecting-IP;')
PY
fi

cat > "$WORK/devmozip" <<'NGINX'
# deploy/setup-host.sh 가 쓴다. joostlean.is-a.dev 의 443 server 블록이 include 한다
# 헤더와 업로드 크기는 경로마다 적는다. location 에 proxy_set_header 가 하나라도 있으면 바깥 설정을 물려받지 않는다
# 업로드 크기 11m 은 팀 nginx(nginx/server.conf)와 같은 값이다. 기본값 1MB로는 게시글 이미지 3장을 올릴 수 없다

# 메신저 WebSocket. 팀 nginx 의 경로에는 /devmozip 이 없어 떼고 보낸다. 타임아웃은 서버 ping(30초)보다 길게 둔다
location = /devmozip/ws/messages {
    proxy_pass http://127.0.0.1:3002/ws/messages;
    proxy_http_version 1.1;
    proxy_set_header Host $http_host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-Host $http_host;
    client_max_body_size 11m;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 75s;
    proxy_send_timeout 75s;
}
# 업로드 이미지. 팀 nginx 의 /images/ 로 보낸다
location ^~ /devmozip/images/ {
    proxy_pass http://127.0.0.1:3002/images/;
    proxy_http_version 1.1;
    proxy_set_header Host $http_host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-Host $http_host;
    client_max_body_size 11m;
}
# 화면과 API. Next.js 의 basePath 가 /devmozip 이라 경로를 그대로 보낸다
location = /devmozip {
    proxy_pass http://127.0.0.1:3002;
    proxy_http_version 1.1;
    proxy_set_header Host $http_host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-Host $http_host;
    client_max_body_size 11m;
}
location ^~ /devmozip/ {
    proxy_pass http://127.0.0.1:3002;
    proxy_http_version 1.1;
    proxy_set_header Host $http_host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-Host $http_host;
    client_max_body_size 11m;
}
NGINX

# ---- 2) 적용. 실패하면 finish 가 되돌린다 ----
# 이전 파일을 보관하고 새 내용을 쓴다. 기존 파일의 권한과 심볼릭 링크는 유지된다
put() {
  mkdir -p "$(dirname "$2")"
  if [ -e "$2" ]; then
    mkdir -p "$BACKUP$(dirname "$2")"
    cp -p "$2" "$BACKUP$2"
  fi
  CHANGED+=("$2")
  cat "$1" > "$2"
}
umask 022
put "$WORK/devmozip" "$SNIPPET"
if [ -s "$WORK/realip" ]; then put "$WORK/realip" "$REAL_IP"; fi
if [ -n "$SITE" ]; then
  put "$WORK/site" "$SITE"
  log "include 를 추가한 파일: $SITE"
else
  log "include 가 이미 있어 사이트 설정은 그대로 둡니다."
fi

nginx -t
systemctl reload nginx
APPLIED=1
if [ -d "$BACKUP" ]; then log "이전 파일: $BACKUP"; fi

# ---- 3) 공개 주소 확인 ----
sleep 1
curl -fsS -m 15 "https://$DOMAIN$HEALTH" || fail "nginx 설정은 적용했지만 https://$DOMAIN$HEALTH 가 응답하지 않습니다. 위의 이전 파일로 되돌릴 수 있습니다."
echo
log "연결 완료: https://$DOMAIN/devmozip"
log "연결을 끊으려면 사이트 설정에서 'include $SNIPPET;' 줄을 지우고 nginx -t && systemctl reload nginx 를 실행합니다."

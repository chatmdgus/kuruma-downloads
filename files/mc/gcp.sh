#!/usr/bin/env bash
# 구글 클라우드 Cloud Shell 에서 실행: 쿠루마 마크 서버용 VM 하나를 만든다. 사용: bash gcp.sh "ssh-ed25519 AAAA... kuruma"
# 여러 번 실행해도 이미 있는 것은 건너뜀. 비용은 무료 체험 크레딧에서 나감.
set -u
KEY="${1:-}"; NAME=kuruma-mc; REGION=asia-northeast1; SSHUSER=kuruma
case "$KEY" in ssh-ed25519\ *|ssh-rsa\ *) ;; *) echo "✖ 열쇠가 빠졌음. PC에서 복사된 명령어 전체를 붙여넣어줘."; exit 1;; esac
PROJ="$(gcloud config get-value project 2>/dev/null)"
if [ -z "$PROJ" ] || [ "$PROJ" = "(unset)" ]; then
  PROJ="$(gcloud projects list --format='value(projectId)' --limit=1 2>/dev/null)"
  [ -n "$PROJ" ] || { echo "✖ 프로젝트가 없음. 화면 위쪽에서 My First Project 를 고른 뒤 다시 실행해줘."; exit 1; }
  gcloud config set project "$PROJ" -q >/dev/null 2>&1
fi
echo "▶ 프로젝트: $PROJ"
echo "▶ 서버 기능 켜는 중 (1~2분 걸림)"
gcloud services enable compute.googleapis.com -q || { echo "✖ 켜지 못함. 무료 체험 가입이 끝났는지 확인해줘."; exit 1; }

IPNAME=$NAME-ip
gcloud compute addresses describe $IPNAME --region=$REGION >/dev/null 2>&1 || gcloud compute addresses create $IPNAME --region=$REGION --network-tier=STANDARD -q || exit 1
IP="$(gcloud compute addresses describe $IPNAME --region=$REGION --format='value(address)')"
echo "▶ 주소: $IP"
gcloud compute firewall-rules describe $NAME-ports >/dev/null 2>&1 || gcloud compute firewall-rules create $NAME-ports --direction=INGRESS --allow=tcp:25565,udp:24454 --target-tags=$NAME --description="Minecraft + voice" -q || exit 1

if [ -n "$(gcloud compute instances list --filter="name=$NAME" --format='value(name)' 2>/dev/null)" ]; then echo "✔ 서버가 이미 있음"; else
  OK=""
  for T in c2d-standard-4 c3d-standard-4 n2d-standard-4 n2-standard-4 e2-standard-4; do
    for Z in b a c; do
      echo "▶ $T ($REGION-$Z) 만들어보는 중"
      if gcloud compute instances create $NAME --zone=$REGION-$Z --machine-type=$T --image-family=ubuntu-2404-lts-amd64 --image-project=ubuntu-os-cloud \
          --boot-disk-size=50GB --boot-disk-type=pd-balanced --address="$IP" --network-tier=STANDARD --tags=$NAME --no-service-account --no-scopes \
          --metadata="ssh-keys=$SSHUSER:$KEY,block-project-ssh-keys=true" -q >/tmp/kc-vm.log 2>&1; then OK="$T"; break 2; fi
      grep -m1 -iE "quota|stockout|exhausted|not available|does not exist|error" /tmp/kc-vm.log | cut -c1-160
      grep -qi quota /tmp/kc-vm.log && break      # 한도 문제면 다른 구역도 같음
    done
  done
  [ -n "$OK" ] || { echo "✖ 서버를 못 만듦. 이 화면을 찍어서 보내줘."; exit 1; }
  echo "✔ $OK 로 만들었음"
fi
echo; echo "================================"; echo "  다 됐음. 서버 IP:  $IP"; echo "================================"

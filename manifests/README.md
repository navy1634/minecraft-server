# Minecraftサーバーの運用

## 初回デプロイ

リポジトリのルートで amd64 イメージを build して push する。

```sh
docker build --platform linux/amd64 --tag registry.local:5000/minecraft-server:25.11.26-beta-2 --file containers/minecraft-server/Dockerfile containers/minecraft-server
docker build --platform linux/amd64 --tag registry.local:5000/minecraft-ops:1.36.6 --file containers/minecraft-ops/Dockerfile containers/minecraft-ops
docker push registry.local:5000/minecraft-server:25.11.26-beta-2
docker push registry.local:5000/minecraft-ops:1.36.6
```

`sandbox-server` 上で PV のディレクトリを作成する。

```sh
sudo install -d -o 1000 -g 1000 -m 0750 /var/lib/minecraft/server
sudo install -d -o 1000 -g 1000 -m 0750 /var/lib/minecraft/backups
```

空のPVCへNeoForgeサーバーを初期配置して、新しいワールドを作成する。旧データやバックアップは不要。
内容のある未初期化PVCは上書きせず、起動を停止する。

```sh
kubectl apply -k manifests/overlays/prd
kubectl -n minecraft rollout status statefulset/minecraft --timeout=10m
```

## server.properties の設定

`manifests/base/server.properties` が設定の全文。
initContainer `apply-server-properties` が Pod の起動ごとに、この内容で `/data/server.properties` を上書きする。

## バックアップの保持数

`minecraft-backup-settings` ConfigMap にある `retention-generations` により、バックアップは最新 X 世代を残す。
PV の 30Gi は使用量制限ではない。サーバーデータと X 世代分の空き容量を確保する。

## バックアップからの復元

手順は [Minecraftサーバーのバックアップ復元](minecraft-backup-restore.md) を参照。

## バージョン更新

手順は [Minecraftサーバーのバージョン更新](../docs/minecraft-version-upgrade.md) を参照。

## 定期運用

CronJob は 20:00 JST に起動し、03:00 に停止、03:10 にバックアップする。

Discord 通知を使う場合は、Webhook URL をリポジトリ外のファイルに保存し、Secret に登録する。

```sh
kubectl create secret generic minecraft-discord --namespace=minecraft --from-file=webhook-url=/path/to/webhook-url --dry-run=client -o yaml | kubectl apply -f -
```

`/path/to/webhook-url` はファイルのパスに置き換える。Secret がない場合、通知は送信されない。

## Argo CDアプリケーションの登録

`main` へのマージ後に Argo CD アプリケーションを一度登録する。

```sh
kubectl apply -k manifests/argocd
```

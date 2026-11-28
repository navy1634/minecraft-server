# Minecraftサーバーのバックアップ復元

復元は20:00 JSTの起動前に終える。バックアップJobの実行中は作業しない。

## サーバーを停止する

対象クラスターのcontextでStatefulSetを停止し、PodとJobが実行中でないことを確認する。

```sh
kubectl -n minecraft scale statefulset/minecraft --replicas=0
kubectl -n minecraft get pods -l app.kubernetes.io/name=minecraft,app.kubernetes.io/component=server
kubectl -n minecraft get jobs
```

## アーカイブを確認する

`sandbox-server`上で復元するアーカイブを選び、破損と空き容量を確認する。

```sh
sudo ls -lth /var/lib/minecraft/backups
BACKUP_FILE=/var/lib/minecraft/backups/minecraft-server-YYYYMMDD-HHMMSS.tar.gz
sudo tar -tzf "$BACKUP_FILE" >/dev/null
sudo du -sh /var/lib/minecraft/server /var/lib/minecraft/backups
sudo df -h /var/lib/minecraft/server /var/lib/minecraft/backups
```

日時を選んだファイル名に置き換える。現在のデータとアーカイブを残したまま展開できる空き容量がなければ中止する。

## データを復元する

現在のデータを退避し、アーカイブを展開する。コマンドは順番に実行し、成功を確認してから次へ進む。

```sh
RESTORE_SUFFIX=$(date +%Y%m%d-%H%M%S)
sudo mv /var/lib/minecraft/server "/var/lib/minecraft/server.pre-restore-${RESTORE_SUFFIX}"
sudo install -d -o 1000 -g 1000 -m 0750 /var/lib/minecraft/server
sudo tar -xzf "$BACKUP_FILE" -C /var/lib/minecraft/server
sudo chown -R 1000:1000 /var/lib/minecraft/server
```

失敗した場合はサーバーを停止したままにし、部分展開したデータを退避して元のデータを戻す。

```sh
kubectl -n minecraft scale statefulset/minecraft --replicas=0
sudo mv /var/lib/minecraft/server "/var/lib/minecraft/server.failed-${RESTORE_SUFFIX}"
sudo mv "/var/lib/minecraft/server.pre-restore-${RESTORE_SUFFIX}" /var/lib/minecraft/server
```

復元に成功したら起動し、Podの状態とワールドを確認する。ワールドを確認するまで退避データを残す。

```sh
kubectl -n minecraft scale statefulset/minecraft --replicas=1
kubectl -n minecraft rollout status statefulset/minecraft --timeout=10m
kubectl -n minecraft logs minecraft-0 -c minecraft --tail=100
```

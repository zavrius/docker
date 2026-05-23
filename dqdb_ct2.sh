nano -w dqdb2_ct2.sh
chmod +x dqdb2_ct2.sh
./dqdb2_ct2.sh


#!/bin/bash

echo "=== Очистка ==="
sudo docker stop dqdb2 2>/dev/null
sudo docker rm dqdb2 2>/dev/null
sudo docker volume rm dqdb2 2>/dev/null

echo "=== Создание контейнера с volume dqdb2 ==="
sudo docker run -itd \
--platform=linux/amd64 \
--restart no \
--name=dqdb2 \
--shm-size=1g \
--env="DISPLAY" \
--volume="/tmp/.X11-unix:/tmp/.X11-unix:rw" \
-p 5446:5445 \
-p 1434:1433 \
-p 1522:1521 \
-v dqdb2:/var/lib/qdatabase-18/data \
qdatabase_docker

echo "=== Ожидание инициализации (20 секунд) ==="
sleep 20

echo "=== Настройка pg_hba.conf ==="
sudo docker exec dqdb2 bash -c 'echo "
# Allow remote connections
host    all             all             0.0.0.0/0               md5
host    all             all             ::/0                    md5" >> /var/lib/qdatabase-18/data/pg_hba.conf'

echo "=== Перезагрузка конфигурации ==="
sudo docker exec dqdb2 kill -HUP 18

echo "=== Проверка статуса ==="
sudo docker ps | grep dqdb2

echo "=== Готово! ==="
echo "Volume: dqdb2"
echo "Порт: 1434"

Скачиваем

# Скачать свежий образ
sudo docker pull postgres:latest

sudo docker image inspect postgres:latest | grep -E "PG_VERSION|PG_MAJOR"
                "PG_MAJOR=18",
                "PG_VERSION=18.4-1.pgdg13+1",



sudo docker run -itd \
  --name=pgsql184-ct1 \
  --restart=no \
  -e POSTGRES_PASSWORD="pass" \
  -e POSTGRES_USER="postgres" \
  -e POSTGRES_DB="mydb" \
  -p 5432:5432 \
  -v pgsql184-ct1:/var/lib/postgresql \
  postgres:latest



# Подключение изнутри контейнера
sudo docker exec -it pgsql184-ct1 psql -U postgres

# Или с хоста (если установлен psql)
psql -h localhost -p 5432 -U postgres




# Или конкретную версию, например 17
sudo docker pull postgres:17 [citation:1][citation:5]
  

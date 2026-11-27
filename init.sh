#!/bin/bash
# Executado UMA vez pelo contêiner MySQL na primeira criação do volume.
set -e
M="mysql -uroot -p${MYSQL_ROOT_PASSWORD}"
$M < /conf/CRM_mini.sql
$M < /conf/02_autenticacao.sql
$M < /conf/03_dados_exemplo.sql
# O app roda em outro contêiner, então o usuário precisa aceitar conexão de rede (só no Docker de teste)
$M -e "CREATE USER IF NOT EXISTS 'saas'@'%' IDENTIFIED BY 'saas'; GRANT ALL ON controle_de_inventario.* TO 'saas'@'%'; FLUSH PRIVILEGES;"

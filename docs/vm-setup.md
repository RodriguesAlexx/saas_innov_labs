# VM: VMware Workstation 17 + Ubuntu Server 26.04 LTS

Confirme as versões disponíveis com `apt policy <pacote>` — nomes/versões podem variar entre releases.

## 1. VM
Crie a VM no Workstation 17 (2 vCPU, 4 GB RAM, 25 GB, rede **NAT** ou **Bridged**) e instale o Ubuntu Server 26.04 LTS com OpenSSH.

## 2. Pacotes
```bash
sudo apt update && sudo apt install -y default-jdk-headless maven git mysql-server tomcat10
java -version          # precisa ser 17 ou superior
mysql --version        # esperado 8.4.x
```
Se `tomcat10` não existir na release, use o Tomcat 10.1 oficial (tar.gz) ou ajuste para a versão disponível (Tomcat 11 também usa Jakarta e aceita este WAR).

## 3. Banco
```bash
sudo mysql < conf/mysql/CRM_mini.sql
mysql -u saas -psaas < conf/mysql/02_autenticacao.sql
mysql -u saas -psaas < conf/mysql/03_dados_exemplo.sql
```
Acesso remoto ao MySQL só se necessário (`bind-address` em `/etc/mysql/mysql.conf.d/mysqld.cnf` e usuário `'saas'@'%'`); em produção, restrinja por IP/firewall.

## 4. Build e deploy
```bash
mvn -DskipTests package
sudo cp target/inventario.war /var/lib/tomcat10/webapps/
sudo journalctl -u tomcat10 -f          # acompanhe o deploy
```
Acesse `http://<IP-da-VM>:8080/inventario/`.

## 5. Variáveis de ambiente (opcional)
```bash
sudo systemctl edit tomcat10
# [Service]
# Environment="DB_URL=jdbc:mysql://localhost:3306/controle_de_inventario?useUnicode=true&characterEncoding=UTF-8&serverTimezone=UTC"
# Environment="DB_USER=saas"
# Environment="DB_PASS=nova-senha-forte"
sudo systemctl restart tomcat10
```

## 6. Firewall
```bash
sudo ufw allow OpenSSH && sudo ufw allow 8080/tcp && sudo ufw enable
```

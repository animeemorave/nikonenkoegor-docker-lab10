# Практическая работа №13

Egor Nikonenko, БПМИ231С.

Локальная платформа: macOS на Apple Silicon, QEMU с ускорением HVF и Lima.
Packer собирает ARM64-образ Ubuntu 24.04, используя Ansible provisioner.
Второй playbook создаёт из этого образа отдельную ВМ Lima `lab13-app`, запускает
Gunicorn и Nginx и проверяет HTTP. Colima использует ту же технологию Lima,
но её существующая ВМ и Docker-контейнеры в этой работе не задействованы.
Облачный аккаунт не нужен.

Внутри ВМ Nginx слушает порт 80 и проксирует запросы Gunicorn на `127.0.0.1:8000`.
Lima перенаправляет порт ВМ 80 на `127.0.0.1:8083` компьютера.
ВМ получает 2 CPU, 2 GiB памяти и диск 12 GiB. Потребуется свободное место также
для базового Ubuntu-образа, готового образа Packer и рабочего диска Lima.

## Установка инструментов

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/packer qemu ansible
```

Lima уже установлена вместе с Colima. Если команды `limactl` нет:

```bash
brew install lima
```

Проверка:

```bash
packer version
ansible-playbook --version
qemu-system-aarch64 --version
limactl --version
```

Если `releases.hashicorp.com` отвечает HTTP 404, собери Packer и плагины
из официальных исходников GitHub:

```bash
brew install go
cd ~/my_hw/nikonenkoegor-docker-lab10/lab13
make tools
.build/bin/packer version
```

Требуется Go не ниже 1.26.11. Скрипт собирает Packer 1.16.3 и те же версии
плагинов QEMU и Ansible, которые указаны в HCL. Сборка требует интернета для
GitHub и Go-модулей и при первом запуске может занять несколько минут.
Готовые инструменты, исходники и Go-кеш находятся в `.build/` и не попадают в Git.
Makefile автоматически выбирает локальный `.build/bin/packer`, если он есть;
менять PATH или повторять установку Packer через Homebrew не требуется.

Установку инструментов выполняем на Mac. Внутри ВМ установку Python, зависимостей
приложения и Nginx выполняет только Ansible во время сборки.

## 1. Сборка образа

```bash
cd ~/my_hw/nikonenkoegor-docker-lab10/lab13
make init
make validate
make build
```

`make init` создаёт временную SSH-пару в `.build/` и выполняет `packer init .`.
Публичный ключ передаётся временной ВМ через cloud-init; пароль не задаётся.
`make validate` форматирует HCL, проверяет Packer и синтаксис обоих playbook.
`make build` повторяет проверки и запускает `packer build .`.
Первый запуск скачивает Ubuntu, плагины и пакеты; ему нужен интернет.
В `Makefile` включён `pipefail`, поэтому сохранение лога через `tee` не скрывает ошибки.

Packer вызывает `ansible/provision.yml`. Роль `web` устанавливает пакеты,
создаёт окружение Python, копирует приложение, настраивает Nginx и systemd.
Службы остаются остановленными и выключенными из автозапуска: их включает второй playbook.
Перед завершением сборки удаляются SSH host keys, очищаются cloud-init и machine-id;
Packer удаляет ключ авторизации сборки. Новая ВМ получает собственные ключи при первом запуске.

**Расположение готового образа:** `.build/image/lab13.qcow2` относительно каталога `lab13`.
Идентификатор сборки находится в `.build/manifest.json`, поле
`builds[-1].custom_data.image_id`; тот же идентификатор записан в образе
в `/etc/lab13-image-id` и выводится на странице приложения.

```bash
cat .build/manifest.json
qemu-img info .build/image/lab13.qcow2
```

Лог сборки сохраняется в `evidence/packer-build.log`.
Готовый диск, временный SSH-ключ, плагины и кеш Packer находятся в `.build/`
и исключены из Git через `.gitignore`.
Базовый Ubuntu-образ скачивается из официального канала `noble/current` с проверкой SHA256;
состав пакетов этого канала со временем меняется. Версии Packer-плагинов и Python-зависимостей закреплены.

## 2. Создание ВМ и запуск приложения

```bash
make deploy
```

`ansible/deploy.yml` выполняет два play:

1. На Mac проверяет образ и manifest, создаёт конфигурацию Lima с путём и SHA256
   образа, создаёт ВМ, если её ещё нет, и запускает её. Затем добавляет SSH-подключение
   в динамический inventory через созданный Lima файл `ssh.config`.
2. Внутри ВМ проверяет идентификатор сборки, включает автозапуск и запускает
   `lab13.service` и `nginx.service`. Проверяет HTTP 200 и идентификатор образа
   сначала внутри ВМ на порту 80, затем с Mac через порт 8083.

Во втором playbook нет установки Python, Flask, Gunicorn или Nginx.
Файл `ansible/vars.yml` содержит `image_path`, `manifest_path`, `vm_name` и `http_port`.
При повторном запуске существующая ВМ используется повторно. Если у одноимённой ВМ
другой исходный образ, его контрольная сумма или HTTP-порт, playbook завершается
ошибкой и не удаляет её автоматически.

```bash
limactl list lab13-app
curl -i http://localhost:8083/
```

Страница: [http://localhost:8083/](http://localhost:8083/).
Лог запуска: `evidence/deploy.log`.

Если порт занят, до первого создания ВМ выбери другой:

```bash
make deploy EXTRA_ARGS='-e http_port=8084'
```

Затем передавай тот же параметр в `make deploy` и `make verify`.
Изменение порта существующей ВМ автоматически не выполняется.

## 3. Перезагрузка и повторный запуск

```bash
make verify
```

Сначала тот же playbook запускается с `verify_reboot=true`: проверяет образ и включает службы,
перезагружает гостевую ОС модулем `ansible.builtin.reboot` и проверяет страницу после
возвращения SSH. После перезагрузки команды запуска служб повторно не выполняются:
HTTP должен восстановиться благодаря systemd.

После возврата SSH playbook выполняет `limactl shell lab13-app -- true`, чтобы
восстановить служебное SSH-соединение Lima для перенаправления портов. Затем
проверяет HTTP внутри ВМ и с Mac. Эта команда не запускает службы приложения.

Затем playbook запускается ещё раз без перезагрузки. В исправном окружении создание
ВМ и её запуск пропускаются, уже работающие службы не меняются. В итоговом recap
ожидается `changed=0` и `failed=0`. Логи: `evidence/reboot.log`, `evidence/repeat.log`.

```bash
limactl list lab13-app
curl -i http://localhost:8083/
```

Повторный запуск должен оставить одну и ту же ВМ с тем же именем и исходным образом.
Для macOS Makefile задаёт `OBJC_DISABLE_INITIALIZE_FORK_SAFETY=YES`, чтобы избежать
сбоев Python при fork в Ansible. Если запускаешь playbook напрямую, используй:

```bash
OBJC_DISABLE_INITIALIZE_FORK_SAFETY=YES ansible-playbook -i ansible/inventory.ini ansible/deploy.yml
```

## Материалы для сдачи

Сдай ссылку на эту ветку Git-репозитория и укажи каталог `lab13/`.
Перед сдачей сохрани реальные результаты; сам код не подтверждает успешную сборку.

```bash
cp .build/manifest.json evidence/manifest.json
qemu-img info .build/image/lab13.qcow2 > evidence/image-info.txt
limactl list lab13-app > evidence/vm-list.txt
curl -i http://localhost:8083/ > evidence/http.txt
```

Дополнительно можно приложить снимки окончания сборки, страницы приложения и
успешных recap первого запуска, перезагрузки и повторного запуска.
Инструкции по содержимому подтверждений — в [evidence/README.md](evidence/README.md).
Перед коммитом проверь `git status`: в репозиторий должны попасть код, README
и выбранные подтверждения, но не `.build/`, образы дисков и SSH-ключи.

## Остановка и новая сборка

```bash
make stop
```

Команда останавливает `lab13-app`; для продолжения выполни `make deploy`.
Если изменял `vm_name`, используй `limactl stop <своё-имя>`.

Повторная сборка в непустую `.build/image` по умолчанию запрещена Packer.
Для новой версии сначала сохрани предыдущие подтверждения, затем перемести старый
каталог образа в резервное место. Существующая ВМ остаётся привязана к прежней сборке;
для новой выбери другое имя и свободный порт, например:

```bash
make deploy EXTRA_ARGS='-e vm_name=lab13-app-v2 -e http_port=8084'
```

Удаление ВМ выполняется только вручную после сохранения результатов:

```bash
limactl stop lab13-app
limactl delete lab13-app
```

## Основание выбора платформы

- [Packer QEMU builder](https://github.com/hashicorp/packer-plugin-qemu/blob/main/docs/builders/qemu.mdx): сборка образа диска и Ansible provisioner в общем pipeline Packer.
- [Настройки QEMU builder](https://github.com/hashicorp/packer-plugin-qemu/blob/main/docs-partials/builder/qemu/Config-not-required.mdx): `disk_image`, `qcow2`, `hvf`, `qemu_binary`, ARM-машина `virt`.
- [Шаблон Lima](https://github.com/lima-vm/lima/blob/master/templates/default.yaml): собственный образ через `images.location`, архитектура `aarch64`, `vmType: qemu` и перенаправление портов.
- [Ansible provisioner](https://github.com/hashicorp/packer-plugin-ansible/blob/main/docs/provisioners/ansible.mdx): запуск playbook на временной ВМ во время сборки.

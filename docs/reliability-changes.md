# Изменения надёжности и окружений разработки

> **Исторический журнал (октябрь 2026).** Часть описанных здесь решений позже
> эволюционировала: `ollama`/`open-webui`, отдельные `devShells`/шаблоны,
> опция `globalToolchains` и обход `pkgs/nvidia-patchelf.nix` были удалены,
> а `legion_laptop` переведён на стандартную загрузку через `boot.kernelModules`.
> Актуальная структура описана в [README.md](../README.md).

Работа ограничена `nixos-config`. Шаблоны не устанавливаются в чужие проекты
автоматически. Добавленные ранее без согласования файлы `llmscan` удалены.

## Что изменилось

- NVIDIA R595: утилиты восстанавливаются из исходных `origBin` и патчатся
  проверенным patchelf 0.15.2. Общий patchelf, версия драйвера и CUDA не меняются.
  `nvidia-smi` проверен на хосте и в Docker CDI; `nvidia-powerd` проходит загрузку
  ELF и ожидаемо требует root для pid-файла. Временный NVML-скрипт Waybar удалён.
- Legion: загрузка привязана к версии ядра и отсутствию уже загруженного модуля.
  Изменение unit не пытается перезагрузить внешний модуль при обычном switch.
- TLP управляет CPU/EPP/boost; auto-cpufreq выключен. На AC остаётся boost,
  на батарее он отключён. Параметры звука, зарядки и ОЗУ не менялись.
- Docker: закреплены digest пяти уже установленных образов; версии приложений,
  volumes, порты и CDI сохраняются.
- SOPS: поддержана миграция WireGuard, Samba, Portainer и WebUI signing key.
  Пока encrypted-файлов нет, используются старые пути. См. [secrets](../secrets/README.md).
- devShells: отдельные Rust, Go, Node, Python и CUDA 13.2 окружения. IDE,
  Python/Jupyter, uv, make, GCC и базовые утилиты остаются глобальными.
  Для возврата остальных toolchains в общий профиль:
  `modules.development.languages.globalToolchains = true;`.
- Явные imports модулей, новые опции Avahi без deprecation, синхронизация
  nix-ld с выбранным драйвером NVIDIA. Никакого framework-переезда.
- Лёгкие проверки `make check`, форматирование `make fmt`, сборка `make build`.
  Нет CI, автоактивации обновлений, backup, snapshots или scrub.

## Применение

Если нужны мигрированные секреты, сначала из корня этого репозитория:

```sh
sudo "$(nix build .#secrets-migrator --no-link --print-out-paths)/bin/migrate-secrets" "$PWD"
git add secrets/*.json
make check
```

Скрипт читает root-owned файлы, шифрует их для существующего SSH host key,
проверяет расшифровку и сохраняет оригиналы. Нужен sudo-пароль владельца.
Он не генерирует новые пароли и не меняет учётные записи. Приватный host key
нужно сохранить отдельно до переустановки машины.

Собрать и установить для следующей загрузки:

```sh
make build
sudo nixos-rebuild boot --flake .#laptop
```

Затем перезагрузиться в удобный момент. Старое работающее ядро не выгружается
во время сборки. После загрузки проверить:

```sh
systemctl --failed
systemctl status legion-laptop-module nvidia-powerd tlp
nvidia-smi -L
docker exec ollama nvidia-smi -L
systemctl --user status dms xdg-desktop-portal xdg-desktop-portal-gnome
```

Изменение EPP/boost и успешный запуск root-служб можно подтвердить только после
активации. Сборка и тест пользовательского бинарника не подменяют эту проверку.

## Окружения разработки

Без изменения файлов проекта, находясь в `nixos-config`:

```sh
nix develop .#rust
nix develop .#go
nix develop .#node
nix develop .#python
nix develop .#cuda
```

Для другого рабочего каталога можно явно выбрать путь к этому flake:
`nix develop /home/n/nixos-config#cuda`. Команда не создаёт flake в проекте.
CUDA окружение использует runtime-библиотеки реального драйвера, не link-time
stubs; CUDA_HOME/CUDA_PATH и TRITON_LIBCUDA_PATH задаются в нём локально.

Шаблоны предназначены для ручного выбора в новой или своей папке:

```sh
nix flake init -t /home/n/nixos-config#rust
# Также доступны go, python, cuda.
direnv allow
```

Эта команда создаёт файлы и выполняется только самим пользователем в выбранном
каталоге. Шаблоны содержат lock Nixpkgs, `.envrc` и исключение `.direnv/`.
Зависимости Python по-прежнему устанавливаются через uv в проектную venv;
существующие окружения не пересоздаются. В Git-проекте новые flake-файлы
должны быть добавлены в Git перед использованием обычного git-flake URL.

## Обновления

`make check` выполняет проверки Nix-конфигурации и ShellCheck мигратора, не
собирает всю систему. `make build` собирает систему отдельно. Форматирование
вызывается вручную; автоматически переписывать репозиторий при сборке нечему.

Для NVIDIA workaround оставлено условие удаления в `pkgs/nvidia-patchelf.nix`:
проверить более новый patchelf на утилитах R595 и убрать pin после успешного теста.
Образы Docker обновляются заменой digest и отдельной проверкой контейнеров;
изменение образа не откатывает состояние его volume.

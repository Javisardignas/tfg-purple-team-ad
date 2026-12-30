# Infraestructura como Código (IaC) — Laboratorio Purple Team AD

Requisitos previos, topología de red, procedimiento de despliegue en tandas y guía de validación de la infraestructura base del laboratorio (**Vagrant + Ansible sobre VirtualBox**).

> **Estado actual:** Infraestructura base desplegada y validada. Las 6 VMs arrancan mediante **Vagrant** con clones enlazados (`linked_clone = true`), direccionamiento estático en *Host-Only* y redes internas `intnet_*`, acceso SSH/WinRM operativo y conectividad verificada desde **Ansible en WSL2** (`ping` / `win_ping`).

---

## 1. Requisitos previos del equipo anfitrión

| Componente | Mínimo viable | Recomendado (entorno de desarrollo) |
| :--- | :--- | :--- |
| **Sistema operativo** | Windows 10/11 x86_64 (PowerShell) + WSL2 (Ubuntu) | Windows 11 x86_64 + WSL2 (Ubuntu) |
| **CPU** | x86_64 con VT-x / AMD-V y **6+ núcleos físicos** *(con 4 núcleos / 8 hilos funcionará, pero más lento y exigiendo arranque en tandas)* | 6–8 núcleos físicos / 12–16 hilos o más |
| **RAM** | **24 GB** para las 6 VMs + SO anfitrión y WSL2 *(16 GB resulta insuficiente con todo levantado)* | **32 GB** |
| **Almacenamiento** | SSD/NVMe local (fuera de Google Drive / OneDrive) para *boxes* `.box`, clones enlazados y copias locales | SSD/NVMe local con ~200 GB libres *(discos dinámicos + respaldos en `C:\vagrant-boxes\`)* |
| **Hipervisor** | Oracle VM VirtualBox **7.2.24 (r175303)** con `VBoxManage` en `PATH` | VirtualBox 7.2.24 (r175303) |
| **Provisión** | **Vagrant** con soporte de clones enlazados (`linked_clone = true`) | Igual |
| **Ansible (WSL2)** | `ansible-core` (`2.20`), `python3-winrm` (`pywinrm`), colecciones `ansible.windows` (`3.3.0`) y `community.windows` (`3.1.0`), cliente OpenSSH | Igual |
| **Red virtual** | Adaptador *Host-Only* `192.168.195.1/24` con servidor DHCP de VirtualBox **desactivado** (`Enabled: No`) | Igual |

> **Presupuesto asignado en `infra/vagrant/Vagrantfile` (6 VMs):** **11 vCPUs y 13 GB de RAM (13 312 MB)**.

> **Nota sobre VirtualBox + WSL2 (modo NEM):** Activar `VirtualMachinePlatform` para WSL2 habilita la capa Hyper-V/NEM (`WinHvPlatform.dll`). Esto reduce el rendimiento frente a la virtualización nativa y puede provocar pausas prolongadas de reloj en invitados Windows (`vmmDevHeartbeatFlatlinedTimer`) si se arrancan varias VMs a la vez. **No se desactiva WSL2** porque aloja el nodo de control de Ansible; se mitiga con el **arranque en tandas** de la sección 4.

---

## 2. Imágenes base (*boxes*) y respaldos locales

Las 4 *boxes* base están respaldadas localmente en `C:\vagrant-boxes\`:

| Imagen / *box* | Sistema operativo | Uso en el laboratorio | Notas |
| :--- | :--- | :--- | :--- |
| `tfg/ubuntu22` | Ubuntu Server 22.04.5 LTS | `WEB-LNX01`, `RTR01` | Python `3.10` |
| `kalilinux/rolling` | Kali Linux (rolling) | `ATK01` | Python `3.13` |
| `gusztavvargadr/windows-server-2022-standard-core` | Windows Server 2022 Standard Core Evaluation (`10.0.20348.2110`) | `DC01`, `SRV01` | Evaluación de 180 días (5 *rearms*, caduca ~`27/06/2027`) |
| `gusztavvargadr/windows-10` | Windows 10 Enterprise Evaluation 22H2 (`10.0.19041.6456`) | `WS01` | Catálogo local `win10-metadata.json` en `C:\vagrant-boxes\`; evaluación de 90 días (1 *rearm*, caduca ~`29/03/2027`). Recordar ejecutar `slmgr.vbs /rearm` antes de que expire. |

> **Aviso sobre las VMs `(base)` en VirtualBox:** Al usar `vb.linked_clone = true`, VirtualBox crea 4 máquinas plantilla apagadas con el sufijo `(base)` junto a las 6 `tfg-ad-*`. **No deben encenderse, borrarse ni agruparse**, ya que los clones enlazados dependen de ellas.

---

## 3. Inventario, interfaces reales y direccionamiento de red

- **Red de gestión (*Host-Only*):** `192.168.195.1/24` (sin puerta de enlace) con DHCP **desactivado**.
- **Adaptador 1 (NAT de Vagrant):** `10.0.2.15/24` en todos los nodos durante despliegue/aprovisionamiento.
- **Subredes internas aisladas (`intnet_*`, sin salida directa a Internet):**
  - `intnet_dmz` (`10.10.10.0/24`) — DMZ
  - `intnet_corp` (`10.10.20.0/24`) — red corporativa (estación cliente)
  - `intnet_core` (`10.10.30.0/24`) — núcleo Active Directory
  - `intnet_ext` (`10.10.99.0/24`) — red externa aislada de ataque

| Nodo (nombre VBox) | SO | vCPU / RAM | Interfaz y gestión (*Host-Only*) | Interfaz e IP en red interna (`intnet_*`) | Puerto gestión |
| :--- | :--- | :---: | :--- | :--- | :---: |
| `DC01` (`tfg-ad-DC01`) | Windows Server 2022 Core Eval | 3 / 3072 MB | `Ethernet 2` · `192.168.195.10` | `Ethernet 3` (`intnet_core`) · `10.10.30.10/24` | WinRM `5985` |
| `SRV01` (`tfg-ad-SRV01`) | Windows Server 2022 Core Eval | 3 / 3072 MB | `Ethernet 2` · `192.168.195.20` | `Ethernet 3` (`intnet_core`) · `10.10.30.20/24` | WinRM `5985` |
| `WS01` (`tfg-ad-WS01`) | Windows 10 Enterprise Eval 22H2 | 1 / 3072 MB | `Ethernet 2` · `192.168.195.30` | `Ethernet 3` (`intnet_corp`) · `10.10.20.10/24` | WinRM `5985` |
| `WEB-LNX01` (`tfg-ad-WEB-LNX01`) | Ubuntu Server 22.04.5 LTS | 1 / 1024 MB | `enp0s8` · `192.168.195.40` | `enp0s9` (`intnet_dmz`) · `10.10.10.10/24` | SSH `22` |
| `ATK01` (`tfg-ad-ATK01`) | Kali Linux (`kalilinux/rolling`) | 2 / 2048 MB | `eth1` · `192.168.195.50` | `eth2` (`intnet_ext`) · `10.10.99.10/24` | SSH `22` |
| `RTR01` (`tfg-ad-RTR01`) | Ubuntu Server 22.04.5 LTS | 1 / 1024 MB | `enp0s8` · `192.168.195.254` | `enp0s9`: `10.10.10.1/24` (`dmz`)<br>`enp0s10`: `10.10.20.1/24` (`corp`)<br>`enp0s16`: `10.10.30.1/24` (`core`)<br>`enp0s17`: `10.10.99.1/24` (`ext`) | SSH `22` |

*(Nota: el adaptador NAT es `Ethernet` en Windows, `enp0s3` en Ubuntu y `eth0` en Kali. En `RTR01`, la numeración PCI salta de `enp0s10` a **`enp0s16` y `enp0s17`**.)*

---

## 4. Orden de arranque recomendado (en tandas)

Ejecutar siempre desde **`infra/vagrant`** en PowerShell y en modo *headless* (sin abrir la ventana gráfica *Mostrar*):

```powershell
Set-Location "C:\Users\withz\Documents\tfg-purple-team-ad\infra\vagrant"
```

### 4.1. Primer despliegue en frío (clonado inicial)

1. **Tanda A — `WS01` en solitario** (evita bloqueos en la fase inicial *Getting ready* de Windows 10 Enterprise):
   ```powershell
   vagrant up WS01
   ```
   > **Importante:** No forzar el apagado (`vagrant halt -f WS01`) durante *Getting ready*. Si se interrumpe, Windows muestra *"The computer restarted unexpectedly..."* y hay que recrear el clon (`vagrant destroy -f WS01 && vagrant up WS01`, rápido gracias a `linked_clone = true`).
2. **Tanda B — Nodos Linux:**
   ```powershell
   vagrant up RTR01 WEB-LNX01 ATK01
   ```
3. **Tanda C — Servidores Windows:**
   ```powershell
   vagrant up DC01 SRV01
   ```

### 4.2. Arranques posteriores (uso diario)

1. **Tanda 1 — Linux ligeras:** `vagrant up RTR01 WEB-LNX01 ATK01`
2. **Tanda 2 — Servidores Windows:** `vagrant up DC01 SRV01`
3. **Tanda 3 — Cliente Windows 10:** `vagrant up WS01`

### 4.3. Apagado, limpieza operativa y destrucción

* **Apagado normal:** `vagrant halt` (o por máquina) para conservar el estado de las VMs.
* **Higiene tras incidencias:** verificar con `Get-Process vagrant, ruby` que no queden procesos colgados ni bloqueos residuales, y confirmar con `git status` que `.vagrant/`, `*.box` y `group_vars/` locales siguen ignorados.
* **Destrucción (`vagrant destroy`):** solo para recrear una VM dañada (ej. `vagrant destroy -f WS01 && vagrant up WS01`) o limpiar el laboratorio al final de una tanda de pruebas; **no** forma parte del arranque normal.

---

## 5. Comandos de verificación rápida

### 5.1. Red *Host-Only* y estado de las VMs (PowerShell)

```powershell
VBoxManage list hostonlyifs | Select-String "Name:|IPAddress:|NetworkMask:|Status:"
VBoxManage list dhcpservers | Select-String "NetworkName:|Enabled:"
Test-Connection -ComputerName 192.168.195.1 -Count 2

Set-Location "C:\Users\withz\Documents\tfg-purple-team-ad\infra\vagrant"
vagrant status
```

### 5.2. Acceso a puertos de gestión desde el anfitrión (PowerShell)

```powershell
@(
  @{ Nodo = "WEB-LNX01"; IP = "192.168.195.40";  Puerto = 22 },
  @{ Nodo = "RTR01";     IP = "192.168.195.254"; Puerto = 22 },
  @{ Nodo = "ATK01";     IP = "192.168.195.50";  Puerto = 22 },
  @{ Nodo = "DC01";      IP = "192.168.195.10";  Puerto = 5985 },
  @{ Nodo = "SRV01";     IP = "192.168.195.20";  Puerto = 5985 },
  @{ Nodo = "WS01";      IP = "192.168.195.30";  Puerto = 5985 }
) | ForEach-Object {
  $res = Test-NetConnection -ComputerName $_.IP -Port$_.Puerto -WarningAction SilentlyContinue
  [PSCustomObject]@{ Nodo = $_.Nodo; IP =$_.IP; Puerto = $_.Puerto; OK =$res.TcpTestSucceeded }
} | Format-Table -AutoSize
```

### 5.3. Comprobación de licencias de evaluación Windows (PowerShell)

```powershell
"DC01","SRV01","WS01" | ForEach-Object {
  vagrant winrm $_ -c 'cscript //nologo C:\Windows\System32\slmgr.vbs /dlv'
}
```

### 5.4. Conectividad desde Ansible (WSL2 / Ubuntu)

Copiar previamente las claves SSH privadas de `.vagrant/machines/<VM>/virtualbox/private_key` a `~/.ssh/` con permisos `600`:

```bash
cd /mnt/c/Users/withz/Documents/tfg-purple-team-ad/infra/ansible
export ANSIBLE_CONFIG="$(pwd)/ansible.cfg"

for vm in WEB-LNX01 RTR01 ATK01; do
  ansible "$vm" -m ansible.builtin.ping \
    -e "ansible_user=vagrant ansible_ssh_private_key_file=$HOME/.ssh/vagrant_${vm}_key"
done

ansible windows -m ansible.windows.win_ping \
  -e "ansible_connection=winrm ansible_port=5985 ansible_winrm_scheme=http ansible_winrm_transport=ntlm ansible_user=vagrant ansible_password=vagrant"
```

---

## 6. Incidencias conocidas y soluciones (VirtualBox 7.2.24 (r175303) + WSL2)

| Síntoma / Incidencia | Causa | Solución |
| :--- | :--- | :--- |
| Pantalla negra parada en `EFI: debug point DXE_AP` | Regresión UEFI de VirtualBox 7.2.24 (r175303) al arrancar Windows con **exactamente `2 vCPUs`** bajo NEM | Evitar `vb.cpus = 2` en VMs Windows: usar `3` en `DC01`/`SRV01` y `1` en `WS01` |
| `WS01` congelada en *Getting ready* o `vmmDevHeartbeatFlatlinedTimer` | Contención de CPU/E/S y relojes en modo NEM con varias VMs activas y 2 GB de RAM | Ejecutar `WS01` sola en el primer arranque con `1 vCPU / 3072 MB`, en modo *headless* |
| Error `The computer restarted unexpectedly...` en `WS01` | Apagado forzado (`vagrant halt -f`) durante la fase inicial de instalación | Recrear el clon limpio: `vagrant destroy -f WS01 && vagrant up WS01` |
| `another process is already executing an action` | Proceso `vagrant`/`ruby` huérfano reteniendo el bloqueo tras cancelar un comando | Revisar con `Get-Process vagrant, ruby`, finalizarlo y verificar que no quede ningún archivo `*lock*` residual |
| `Test-NetConnection 127.0.0.1 -Port <NAT>` devuelve `True` pero Vagrant agota el timeout | VirtualBox abre el puerto NAT en el anfitrión aunque Windows aún no responda por dentro | Comprobar WinRM real con `curl.exe -i --max-time 5 http://127.0.0.1:<PUERTO>/wsman` |
| Pausas largas recurrentes en modo NEM | Interferencia de *Integridad de memoria* (*Core Isolation*) con VirtualBox + WSL2 | Como último recurso, desactivar *Integridad de memoria* en Seguridad de Windows y reiniciar el anfitrión (WSL2 sigue operativo) |
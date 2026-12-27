# Infraestructura como Código (IaC) — Laboratorio Purple Team AD

Requisitos previos, topología de red y guía de inicialización y validación de la infraestructura base del laboratorio (Terraform + Ansible sobre VirtualBox).

> **Estado actual:** Estructura modular de Terraform (creación/destrucción de chasis y red de las 6 VMs) e inventario/playbook base de Ansible. La provisión de imágenes con SO, IPs estáticas en invitado y servicios se realiza en fases posteriores.

## 1. Requisitos previos del equipo anfitrión

* **Hardware:** Estación x86_64 con virtualización hardware (VT-x / AMD-V), mínimo 16 GB de RAM recomendados (el laboratorio asigna **11,5 GB / 9 vCPUs** a las 6 VMs; disco máximo estimado 184 GB en VDI dinámico) y almacenamiento SSD local (fuera de Google Drive / OneDrive).
* **Hipervisor:** Oracle VM VirtualBox **7.0.12** con `VBoxManage` incluido en la variable `PATH`.
* **Terraform:** `>= 1.4` (usa el recurso nativo `terraform_data`; validado con v1.17.3).
* **Ansible:** Nodo de control en WSL2 (Ubuntu) o Linux. Para la conexión real contra nodos Windows se requiere `pywinrm` (WinRM) y cliente SSH para nodos Linux.

> **Nota sobre VirtualBox + WSL2:** Activar `VirtualMachinePlatform` para WSL2 habilita la capa Hyper-V/NEM en Windows. Si al arrancar VMs con sistema operativo aparece el icono de la tortuga verde o pérdida de rendimiento, convendrá valorar ajustes del hipervisor o ejecutar Ansible desde una alternativa Linux dedicada.

## 2. Inventario y direccionamiento de red

* **Red de gestión (*Host-Only*):** `192.168.195.1/24` (sin puerta de enlace) con DHCP de VirtualBox **desactivado** (`Enabled: No`).
* **Subredes internas aisladas (`intnet_*`, sin salida a Internet):**
  * `intnet_dmz` (`10.10.10.0/24`) — DMZ
  * `intnet_corp` (`10.10.20.0/24`) — red corporativa (estación cliente)
  * `intnet_core` (`10.10.30.0/24`) — núcleo Active Directory
  * `intnet_ext` (`10.10.99.0/24`) — red externa aislada de ataque

| Nodo | SO (`ostype`) | vCPU / RAM | IP gestión | Red interna / IP |
| :--- | :--- | :---: | :--- | :--- |
| `DC01` | `Windows2022_64` | 2 / 3072 MB | `192.168.195.10` | `intnet_core` · `10.10.30.10` |
| `SRV01` | `Windows2022_64` | 2 / 3072 MB | `192.168.195.20` | `intnet_core` · `10.10.30.20` |
| `WS01` | `Windows10_64` | 1 / 2048 MB | `192.168.195.30` | `intnet_corp` · `10.10.20.10` |
| `WEB-LNX01` | `Ubuntu_64` | 1 / 1024 MB | `192.168.195.40` | `intnet_dmz` · `10.10.10.10` |
| `ATK01` | `Debian_64` (Kali) | 2 / 2048 MB | `192.168.195.50` | `intnet_ext` · `10.10.99.10` |
| `RTR01` | `Linux_64` | 1 / 512 MB | `192.168.195.254` | `.10.1` / `.20.1` / `.30.1` / `.99.1` |

*(Nota: la interfaz gráfica de VirtualBox muestra 4 pestañas de red, pero el chipset PIIX3 admite hasta 8 adaptadores mediante `VBoxManage`; `RTR01` emplea `nic1`–`nic5`.)*

Verificación rápida de la red *Host-Only* desde PowerShell:

```powershell
VBoxManage list hostonlyifs | Select-String "Name:|IPAddress:|NetworkMask:|Status:"
VBoxManage list dhcpservers | Select-String "NetworkName:|Enabled:"
Test-Connection -ComputerName 192.168.195.1 -Count 2
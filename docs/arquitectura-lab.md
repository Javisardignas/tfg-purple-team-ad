# Arquitectura y Topología del Laboratorio (M1)

Este documento constituye el plano técnico completo del laboratorio de Active Directory (`corp.local`) tipo GOAD para la plataforma de *Purple Teaming*. Define la infraestructura virtualizada (ya implementada), el inventario de nodos, la segmentación de red, el catálogo de vulnerabilidades reproducibles y el perfil de tráfico benigno.

---

## 1. Hipervisor, Proveedor y Stack de Automatización (IaC)

- **Equipo anfitrión de desarrollo:** Estación de trabajo de escritorio con **32 GB de RAM**, CPU x86_64 multinúcleo con virtualización hardware (VT-x/AMD-V) y almacenamiento SSD/NVMe local.
- **Requisitos mínimos del anfitrión:** **24 GB de RAM** (16 GB resulta insuficiente con las 6 VMs activas), CPU x86_64 con VT-x/AMD-V y **6+ núcleos físicos**, SSD local y despliegue escalonado por tandas bajo Hyper-V/WSL2.
- **Hipervisor:** Oracle VM VirtualBox **7.2.24 (r175303)** (licencia abierta GPLv3).
- **Provisión de infraestructura (implementado):** **Vagrant** (`infra/vagrant/Vagrantfile`) con el proveedor `virtualbox`, clones enlazados (`linked_clone = true`) y 4 *boxes* base respaldadas localmente en `C:\vagrant-boxes\`:
  - `tfg/ubuntu22` (Ubuntu Server 22.04.5 LTS)
  - `kalilinux/rolling` (Kali Linux)
  - `gusztavvargadr/windows-server-2022-standard-core` (Windows Server 2022 Standard Core Evaluation)
  - `gusztavvargadr/windows-10` con catálogo local `win10-metadata.json` (Windows 10 Enterprise Evaluation 22H2)
  - *Evolución desde la fase inicial:* inicialmente se evaluó **Terraform** (`terraform_data` + `VBoxManage`, tras descartar `terra-farm/virtualbox` `0.2.2-alpha.1` y `eran132/virtualbox` `2.1.1`). Se migró a **Vagrant** para resolver de forma directa y reproducible la provisión de imágenes con SO, *Guest Additions*, discos, clones enlazados y red estática sin DHCP.
- **Configuración y aprovisionamiento:** **Ansible** (`ansible-core 2.20`) ejecutado desde **WSL2 (Ubuntu)** con `pywinrm` (`ansible.windows 3.3.0`, `community.windows 3.1.0`) para WinRM en Windows y OpenSSH en Linux.
- **Despliegue escalonado (modo NEM):** Con WSL2/Hyper-V activo, VirtualBox opera en modo NEM (`WinHvPlatform.dll`). Para evitar contención de CPU/E/S y bloqueos de reloj (`vmmDevHeartbeatFlatlinedTimer`), el encendido se realiza en tandas (véase `infra/README.md`). El fallo UEFI `EFI: debug point DXE_AP` de VirtualBox 7.2.24 (r175303) con `2 vCPUs` se mitiga usando `3 vCPUs` en `DC01`/`SRV01` y `1 vCPU` en `WS01`.

---

## 2. Inventario de Nodos y Recursos Hardware (implementado)

| Nodo | Rol en el Laboratorio | Sistema Operativo / *Box* | vCPUs | RAM | Disco (techo VDI dinámico est.) |
| :--- | :--- | :--- | :---: | :---: | :---: |
| **`DC01`** | Controlador de Dominio (`corp.local`), DNS integrado, Kerberos KDC, LDAP, GPO | Windows Server 2022 Standard Core Eval (`10.0.20348`, 180 días) | 3 | 3 GB | 45 GB |
| **`SRV01`** | Servidor miembro: AD CS (certificados), recurso SMB corporativo y servicio MSSQL | Windows Server 2022 Standard Core Eval (`10.0.20348`, 180 días) | 3 | 3 GB | 45 GB |
| **`WS01`** | Estación cliente corporativa unida al dominio (`corp.local`), Sysmon y tráfico benigno | Windows 10 Enterprise Eval 22H2 (`10.0.19041.6456`, 90 días) | 1 | 3 GB | 40 GB |
| **`WEB-LNX01`** | Servidor Linux en DMZ (aplicación web interna y pivote Linux -> Windows) | Ubuntu Server 22.04.5 LTS (`tfg/ubuntu22`, Python `3.10`) | 1 | 1 GB | 20 GB |
| **`ATK01`** | Nodo atacante externo aislado detrás de `RTR01` (ejecución de cadenas de ataque) | Kali Linux (`kalilinux/rolling`, Python `3.13`) | 2 | 2 GB | 30 GB |
| **`RTR01`** | Enrutador y cortafuegos virtual entre las 4 subredes `intnet` (IP forwarding + `nftables`, `systemd`) | Ubuntu Server 22.04.5 LTS (`tfg/ubuntu22`, Python `3.10`) | 1 | 1 GB | Según *box* Ubuntu |
| **Total VMs** | **6 Máquinas Virtuales** | — | **11** | **13 GB** | **~184 GB+** |

---

## 3. Diagrama de Red y Segmentación Aislada

```text
PC ANFITRION (Windows, 32 GB RAM) — [Orquestador (Vagrant) + WSL2 (Ansible)]
IP Gestion (Host-Only): 192.168.195.1
 |
 |  Plano de Gestion y Telemetria (Host-Only: 192.168.195.0/24, DHCP desactivado)
 |
 +-- DC01      (Ethernet 2: 192.168.195.10)  |  Ethernet 3 (intnet_core): 10.10.30.10/24  (GW: 10.10.30.1)
 +-- SRV01     (Ethernet 2: 192.168.195.20)  |  Ethernet 3 (intnet_core): 10.10.30.20/24  (GW: 10.10.30.1)
 +-- WS01      (Ethernet 2: 192.168.195.30)  |  Ethernet 3 (intnet_corp): 10.10.20.10/24  (GW: 10.10.20.1)
 +-- WEB-LNX01 (enp0s8:     192.168.195.40)  |  enp0s9     (intnet_dmz):  10.10.10.10/24  (GW: 10.10.10.1)
 +-- ATK01     (eth1:       192.168.195.50)  |  eth2       (intnet_ext):  10.10.99.10/24  (GW: 10.10.99.1, ruta 10.10.0.0/16)
 +-- RTR01     (enp0s8:     192.168.195.254) |  Enrutamiento inter-subred (nftables + systemd):
- enp0s9  (intnet_dmz):  10.10.10.1/24
- enp0s10 (intnet_corp): 10.10.20.1/24
- enp0s16 (intnet_core): 10.10.30.1/24
- enp0s17 (intnet_ext):  10.10.99.1/24

Flujo de ataque simulado (sin atravesar la red de gestion Host-Only):
ATK01 (intnet_ext: 10.10.99.10) ---> RTR01 (nftables) ---> WEB-LNX01 (intnet_dmz: 10.10.10.10) ---> ...
```

### Criterios de aislamiento
1. **Servidor DHCP de VirtualBox desactivado** en *Host-Only*; direccionamiento estático en las interfaces de gestión y `intnet_*`.
2. **Sin salida directa a Internet en `intnet_*`:** las 4 subredes internas carecen de NAT directo.
3. **Separación de planos:** `192.168.195.0/24` (*Host-Only*) se dedica exclusivamente a gestión (Ansible/WinRM/SSH) y futura telemetría hacia `192.168.195.1`.
4. **Política base de filtrado en `RTR01` (`nftables`, pendiente de aprovisionar con Ansible):** desde `intnet_ext` (`10.10.99.10`) solo se permitirá alcanzar los puertos expuestos de `WEB-LNX01` (`10.10.10.10`), bloqueando el acceso directo a `intnet_corp` e `intnet_core`.

---

## 4. Plan de Direccionamiento IP Estático (implementado)

| Nodo | Adaptador 1 (NAT Vagrant) | Adaptador 2 (Gestión *Host-Only*) | Adaptador(es) de Red Interna (`intnet_*`) | Máscara | Puerta de Enlace (interna) | DNS Primario (objetivo) |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: |
| **Anfitrión** | — | `192.168.195.1` | — | `/24` | — | — |
| **`DC01`** | `Ethernet` (`10.0.2.15`) | `Ethernet 2` (`192.168.195.10`) | `Ethernet 3`: `10.10.30.10` (`intnet_core`) | `/24` | `10.10.30.1` | `127.0.0.1` |
| **`SRV01`** | `Ethernet` (`10.0.2.15`) | `Ethernet 2` (`192.168.195.20`) | `Ethernet 3`: `10.10.30.20` (`intnet_core`) | `/24` | `10.10.30.1` | `10.10.30.10` |
| **`WS01`** | `Ethernet` (`10.0.2.15`) | `Ethernet 2` (`192.168.195.30`) | `Ethernet 3`: `10.10.20.10` (`intnet_corp`) | `/24` | `10.10.20.1` | `10.10.30.10` |
| **`WEB-LNX01`** | `enp0s3` (`10.0.2.15`) | `enp0s8` (`192.168.195.40`) | `enp0s9`: `10.10.10.10` (`intnet_dmz`) | `/24` | `10.10.10.1` | `10.10.30.10` |
| **`ATK01`** | `eth0` (`10.0.2.15`) | `eth1` (`192.168.195.50`) | `eth2`: `10.10.99.10` (`intnet_ext`) | `/24` | `10.10.99.1` *(ruta `10.10.0.0/16`)* | — |
| **`RTR01`** | `enp0s3` (`10.0.2.15`) | `enp0s8` (`192.168.195.254`) | `enp0s9`: `10.10.10.1` (`intnet_dmz`)<br>`enp0s10`: `10.10.20.1` (`intnet_corp`)<br>`enp0s16`: `10.10.30.1` (`intnet_core`)<br>`enp0s17`: `10.10.99.1` (`intnet_ext`) | `/24` | — | — |

---

## 5. Catálogo de las 4 Debilidades Reproducibles de Active Directory (diseño objetivo)

| ID | Debilidad | Nodo / Objeto | Configuración Inyectada por Ansible | MITRE ATT&CK | Telemetría Clave |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`DEB-01`** | **ACLs inseguras** | `DC01`: `soporte_ti` -> `Operadores_TI` / `svc_backup` | Permisos `GenericAll` / `WriteDacl` / `WriteProperty` sobre `msDS-KeyCredentialLink`. | `T1098` | `4662`, `5136`, `4728`, `4738` |
| **`DEB-02`** | **Delegaciones Kerberos** | `SRV01` y cuenta `svc_app` | *Constrained Delegation* (`S4U2Self`/`S4U2Proxy`) hacia `cifs/DC01.corp.local` (opción a *Unconstrained*). | `T1550.003` / `T1134` | `4768`, `4769`, `4738`, `4624` |
| **`DEB-03`** | **Plantillas AD CS (ESC1)** | `SRV01`, plantilla `Corp-Auth-ESC1` | *Enrollee supplies subject* activo, EKU *Client Authentication*, sin *Manager Approval*. | `T1649` | `4886`, `4887`, `4768` |
| **`DEB-04`** | **Credenciales expuestas** | `SRV01` (SMB), `DC01` (`svc_sql`, `svc_legacy`) | Script en texto claro en SMB y `description` LDAP, *Kerberoasting* (`svc_sql`) y *AS-REP Roasting* (`svc_legacy`). | `T1552.001`, `T1558.003`, `T1558.004` | `5140`, `5145`, `4769` (`0x17`), `4768` |

---

## 6. Perfil de Tráfico Benigno (Simulador de Ruido — diseño objetivo)

Cuentas estándar: `laura.lopez`, `carlos.ruiz`, `maria.gonzalez`, `pedro.sanz` (perfiles de intensidad `low`, `medium`, `high` con registro *ground truth* en JSON).

| Categoría | Acción Simulada | Origen -> Destino | Frecuencia Base (±30 %) | Eventos Esperados |
| :--- | :--- | :--- | :--- | :--- |
| **Logons periódicos** | Inicios/cierres de sesión y renovación Kerberos AES (`0x12`). | `WS01` -> `DC01` / `SRV01` | Cada 5–10 min | `4624` (2/3), `4634`, `4768`, `4769` |
| **Consultas LDAP** | Búsquedas acotadas sobre `OU=Departamentos`. | `WS01` -> `DC01` (`389`) | Cada 3–8 min | Auditoría LDAP / Sysmon ID `3` |
| **Acceso SMB** | Lectura/escritura de documentos en `\\SRV01\Compartido\Departamentos\` y `SYSVOL`. | `WS01` -> `SRV01` / `DC01` (`445`) | Cada 4–12 min | `5140`, `5145`, Sysmon ID `11` |
| **Tareas programadas** | Scripts PowerShell benignos, `gpupdate` y HTTP interno hacia DMZ. | `WS01` -> Local / `WEB-LNX01` (`80`) | Cada 15–30 min | `4688`, `4698`, `4702`, Sysmon `1`/`3` |
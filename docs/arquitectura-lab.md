# Arquitectura y Topología del Laboratorio (M1)

Este documento constituye el plano técnico completo del laboratorio de Active Directory (`corp.local`) tipo GOAD para la plataforma de *Purple Teaming*. Define la infraestructura virtualizada, el inventario de nodos, la segmentación de red, el catálogo de vulnerabilidades reproducibles y el perfil de tráfico benigno que generará el simulador de ruido.

---

## 1. Hipervisor, Proveedor y Stack de Automatización (IaC)

- **Equipo anfitrión:** Estación de trabajo de escritorio con **32 GB de RAM**, CPU x86_64 multinúcleo con virtualización hardware (VT-x/AMD-V) y almacenamiento SSD.
- **Hipervisor:** Oracle VM VirtualBox 7.0.12 (licencia abierta GPLv3).
- **Provisión de infraestructura:** **Terraform** (`v1.17.3`, requiere `>= 1.4`) mediante el recurso nativo **`terraform_data` + `VBoxManage`** (encapsulado en scripts PowerShell en `infra/terraform/modules/vbox_vm/scripts/`) y `triggers_replace` para recrear la VM si cambia algún parámetro en `terraform.tfvars`.
  - *Motivo del descarte de proveedores comunitarios:* `terra-farm/virtualbox` (`0.2.2-alpha.1`) ignora `status = "poweroff"` y falla en `guestproperty` sin DHCP ni *Guest Additions*; `eran132/virtualbox` (`2.1.1`) falla al instalarse en Windows (`provider binary not found`).
  - *Limitación actual / Issue #5:* `terraform_data` compara `tfvars` contra `terraform.tfstate` (no contra cambios manuales en VirtualBox) y actualmente solo genera los chasis de las VMs; el mecanismo de disco, SO base e IP estática sin DHCP (Packer + `clonevm`, Vagrant o instalación desatendida) se concretará en la Issue #5.
- **Configuración y aprovisionamiento:** **Ansible** (WinRM para nodos Windows y SSH para nodos Linux) para enrutamiento/firewall en `RTR01`, promoción de AD, despliegue de Sysmon, envío de logs, inyección modular de debilidades, preparación de `ATK01` y simulador de ruido.

---

## 2. Inventario de Nodos y Recursos Hardware

| Nodo | Rol en el Laboratorio | Sistema Operativo / Entorno | vCPUs | RAM | Disco (VDI dinámico) |
| :--- | :--- | :--- | :---: | :---: | :---: |
| **`DC01`** | Controlador de Dominio (`corp.local`), DNS integrado, Kerberos KDC, LDAP, GPO | Windows Server 2022 Standard | 2 | 3 GB | 45 GB |
| **`SRV01`** | Servidor miembro: AD CS (certificados), recurso SMB corporativo y servicio MSSQL | Windows Server 2022 Standard | 2 | 3 GB | 45 GB |
| **`WS01`** | Estación cliente corporativa unida al dominio (`corp.local`), Sysmon y tráfico benigno | Windows 10 Pro (22H2) | 1 | 2 GB | 40 GB |
| **`WEB-LNX01`** | Servidor Linux en DMZ (aplicación web interna y pivote Linux -> Windows) | Ubuntu Server 22.04 LTS | 1 | 1 GB | 20 GB |
| **`ATK01`** | Nodo atacante externo aislado detrás de `RTR01` (ejecución de cadenas de ataque) | Kali Linux (base Debian 64-bit) | 2 | 2 GB | 30 GB |
| **`RTR01`** | Enrutador y cortafuegos virtual entre las 4 subredes `intnet` (IP forwarding + `nftables`) | Alpine Linux 3.x (sin GUI) | 1 | 0,5 GB | 4 GB |
| **Orquestador / SIEM** | CLI de orquestación (Terraform + Ansible) y stack SIEM + Dashboard | Host Windows (32 GB) + Docker / Python | — | ~2 GB (Docker) | — |
| **Total VMs** | **6 Máquinas Virtuales** | — | **9** | **11,5 GB** | **184 GB** |

---

## 3. Diagrama de Red y Segmentación Aislada

```text
PC ANFITRION (Windows, 32 GB RAM) — [Orquestador (Terraform/Ansible/CLI) + SIEM]
IP Gestion (Host-Only): 192.168.195.1
 |
 |  Plano de Gestion y Telemetria (Host-Only: 192.168.195.0/24, DHCP desactivado)
 |
 +-- DC01      (192.168.195.10)  |  intnet_core: 10.10.30.10/24  (GW: 10.10.30.1)
 +-- SRV01     (192.168.195.20)  |  intnet_core: 10.10.30.20/24  (GW: 10.10.30.1)
 +-- WS01      (192.168.195.30)  |  intnet_corp: 10.10.20.10/24  (GW: 10.10.20.1)
 +-- WEB-LNX01 (192.168.195.40)  |  intnet_dmz:  10.10.10.10/24  (GW: 10.10.10.1)
 +-- ATK01     (192.168.195.50)  |  intnet_ext:  10.10.99.10/24  (GW: 10.10.99.1, ruta 10.10.0.0/16)
 +-- RTR01     (192.168.195.254) |  Enrutamiento inter-subred (firewall nftables):
                                    - eth1 (intnet_dmz):  10.10.10.1/24
                                    - eth2 (intnet_corp): 10.10.20.1/24
                                    - eth3 (intnet_core): 10.10.30.1/24
                                    - eth4 (intnet_ext):  10.10.99.1/24

Flujo de ataque simulado (sin atravesar la red de gestion Host-Only):
ATK01 (intnet_ext: 10.10.99.10) ---> RTR01 (nftables) ---> WEB-LNX01 (intnet_dmz: 10.10.10.10) ---> ...
```

### Criterios de aislamiento
1. **Servidor DHCP de VirtualBox desactivado** en todas las redes; direccionamiento 100 % estático.
2. **Sin salida directa a Internet** en las redes internas `intnet_*` durante la ejecución de pruebas.
3. **Separación de planos:** `192.168.195.0/24` (*Host-Only*) se dedica exclusivamente a gestión (Ansible/WinRM/SSH, control del orquestador) y envío de telemetría hacia `192.168.195.1`. El atacante `ATK01` no dispone de puerta de enlace ni DNS en la interfaz *Host-Only*; todo ataque sale por `intnet_ext` (`10.10.99.10`) atravesando `RTR01`.
4. **Política base de filtrado en `RTR01` (`nftables`):** desde `intnet_ext` (`10.10.99.10`) solo se permite alcanzar los puertos expuestos de `WEB-LNX01` (`10.10.10.10` en `intnet_dmz`), bloqueando el acceso directo a `intnet_corp` e `intnet_core`. *(Nota: la 5.ª tarjeta de red de `RTR01` —`nic5` / `intnet_ext`— se configura mediante `VBoxManage`, que admite hasta 8 adaptadores aunque la interfaz gráfica muestre 4.)*

---

## 4. Plan de Direccionamiento IP Estático

| Nodo | Adaptador 1 (Gestión *Host-Only*) | Adaptador(es) de Red Interna (`intnet`) | Máscara | Puerta de Enlace | DNS Primario |
| :--- | :--- | :--- | :---: | :---: | :---: |
| **Orquestador / SIEM (Host)** | `192.168.195.1` | — | `/24` | — | — |
| **`DC01`** | `192.168.195.10` | `10.10.30.10` (`intnet_core`) | `/24` | `10.10.30.1` | `127.0.0.1` |
| **`SRV01`** | `192.168.195.20` | `10.10.30.20` (`intnet_core`) | `/24` | `10.10.30.1` | `10.10.30.10` |
| **`WS01`** | `192.168.195.30` | `10.10.20.10` (`intnet_corp`) | `/24` | `10.10.20.1` | `10.10.30.10` |
| **`WEB-LNX01`** | `192.168.195.40` | `10.10.10.10` (`intnet_dmz`) | `/24` | `10.10.10.1` | `10.10.30.10` |
| **`ATK01`** | `192.168.195.50` | `10.10.99.10` (`intnet_ext`) | `/24` | `10.10.99.1` *(ruta `10.10.0.0/16`)* | — |
| **`RTR01`** | `192.168.195.254` | `10.10.10.1` (`intnet_dmz`)<br>`10.10.20.1` (`intnet_corp`)<br>`10.10.30.1` (`intnet_core`)<br>`10.10.99.1` (`intnet_ext`) | `/24` | — | — |

---

## 5. Catálogo de las 4 Debilidades Reproducibles de Active Directory

| ID | Debilidad | Nodo / Objeto | Configuración Inyectada por Ansible | MITRE ATT&CK | Telemetría Clave |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`DEB-01`** | **ACLs inseguras** | `DC01`: `soporte_ti` -> `Operadores_TI` / `svc_backup` | Permisos `GenericAll` / `WriteDacl` / `WriteProperty` sobre `msDS-KeyCredentialLink`. | `T1098` | `4662`, `5136`, `4728`, `4738` |
| **`DEB-02`** | **Delegaciones Kerberos** | `SRV01` y cuenta `svc_app` | *Constrained Delegation* (`S4U2Self`/`S4U2Proxy`) hacia `cifs/DC01.corp.local` (opción a *Unconstrained*). | `T1550.003` / `T1134` | `4768`, `4769`, `4738`, `4624` |
| **`DEB-03`** | **Plantillas AD CS (ESC1)** | `SRV01`, plantilla `Corp-Auth-ESC1` | *Enrollee supplies subject* activo, EKU *Client Authentication*, sin *Manager Approval*. | `T1649` | `4886`, `4887`, `4768` |
| **`DEB-04`** | **Credenciales expuestas** | `SRV01` (SMB), `DC01` (`svc_sql`, `svc_legacy`) | Script en texto claro en SMB y `description` LDAP, *Kerberoasting* (`svc_sql`) y *AS-REP Roasting* (`svc_legacy`). | `T1552.001`, `T1558.003`, `T1558.004` | `5140`, `5145`, `4769` (`0x17`), `4768` |

---

## 6. Perfil de Tráfico Benigno (Simulador de Ruido)

Cuentas estándar: `laura.lopez`, `carlos.ruiz`, `maria.gonzalez`, `pedro.sanz` (perfiles de intensidad `low`, `medium`, `high` con registro *ground truth* en JSON).

| Categoría | Acción Simulada | Origen -> Destino | Frecuencia Base (±30 %) | Eventos Esperados |
| :--- | :--- | :--- | :--- | :--- |
| **Logons periódicos** | Inicios/cierres de sesión y renovación Kerberos AES (`0x12`). | `WS01` -> `DC01` / `SRV01` | Cada 5–10 min | `4624` (2/3), `4634`, `4768`, `4769` |
| **Consultas LDAP** | Búsquedas acotadas sobre `OU=Departamentos`. | `WS01` -> `DC01` (`389`) | Cada 3–8 min | Auditoría LDAP / Sysmon ID `3` |
| **Acceso SMB** | Lectura/escritura de documentos en `\\SRV01\Compartido\Departamentos\` y `SYSVOL`. | `WS01` -> `SRV01` / `DC01` (`445`) | Cada 4–12 min | `5140`, `5145`, Sysmon ID `11` |
| **Tareas programadas** | Scripts PowerShell benignos, `gpupdate` y HTTP interno hacia DMZ. | `WS01` -> Local / `WEB-LNX01` (`80`) | Cada 15–30 min | `4688`, `4698`, `4702`, Sysmon `1`/`3` |
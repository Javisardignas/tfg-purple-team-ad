# tfg-purple-team-ad

Plataforma de *Purple Teaming* y SIEM propio para evaluar y mejorar la cobertura de detección frente a ataques en Active Directory mediante MITRE ATT&CK y reglas Sigma.

Trabajo Fin de Grado — Grado en Ingeniería Informática (Universidad de Burgos).

## Documentación principal

- **Memoria del TFG:** [docs/memoria.pdf](docs/memoria.pdf)
- **Anexos:** [docs/anexos.pdf](docs/anexos.pdf)
- **Arquitectura del laboratorio:** [docs/arquitectura-lab.md](docs/arquitectura-lab.md)
- **Infraestructura y requisitos previos:** [infra/README.md](infra/README.md)
- **Seguimiento del proyecto:** [Tablero Kanban / Roadmap](https://github.com/users/Javisardignas/projects/2)

## Estructura del repositorio

```text
tfg-purple-team-ad/
├── infra/      # Infraestructura como código (Vagrant y Ansible) sobre VirtualBox
├── cli/        # CLI de orquestación del laboratorio en Python (en desarrollo)
├── attacks/    # Cadenas de ataque automatizadas mapeadas a MITRE ATT&CK (pendiente)
├── telemetry/  # Configuraciones de recolección/Sysmon y reglas Sigma (pendiente)
├── siem/       # Ingesta, normalización, correlación y panel del SIEM propio (pendiente)
└── docs/       # Memoria y anexos en LaTeX, PDFs compilados y diseño del laboratorio
```
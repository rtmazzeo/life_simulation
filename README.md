# life_simulation — Evolution Simulator

Simulação de evolução em 2D, feita em Godot 4.7.2 com GDScript.
Arquitetura em [docs/ARQUITETURA.md](docs/ARQUITETURA.md).

## Como abrir
No Godot, **Importar** → escolha `project.godot` → **F5**.

## Testes
```
godot --headless --import
godot --headless -s tests/run_tests.gd
godot --headless -s tests/long_tests.gd
```
Os mesmos testes rodam no GitHub a cada pull request e a cada envio ao `main` (`.github/workflows/testes.yml`).

## Estado
Entrega 1 (fase 1): relógio, terreno, ciclo solar, temperatura e interface básica.
Faltam: vento, umidade, chuva, água, solo, eventos, registro e salvar/carregar.
Os valores do bioma são apenas de teste.

## Modo de tempo longo
100.000 anos com 10 espécies: veja [docs/RESULTADOS_100MIL.md](docs/RESULTADOS_100MIL.md).

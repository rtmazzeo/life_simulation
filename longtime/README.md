# Motor de tempo longo (protótipo)

> **Protótipo.** Este motor usa 64 regiões inventadas e clima de teste, não o ambiente da Várzea do Sol Manchado. Ele vai passar a consumir resumos anuais gerados pelo motor horário da Várzea. Os resultados dele não valem como conclusões sobre o mundo.

Passo de 1 ano, populações por região e 4 características por espécie (temperatura ideal, tolerância à seca, resistência à fuligem e tamanho).

```
godot --headless -s longtime/run.gd -- --years=100000 --seed=1 --soot=1
```

# Lernjournal Modul 324: Continuous Delivery auf AWS

**Cedric Fischer | 7. Dezember 2026**

## Warum wir feste Versionen brauchen

Im Modul 324 betreibt unser Team zwei Microservices. In P4 ging es darum, die in Staging geprüften Versionen unverändert nach Produktion zu bringen. Mein Teil als Ops war die Deployment-Pipeline. Das Problem mit `latest`: Zwischen dem Staging-Test und der Produktionsfreigabe kann ein neues Image unter diesem Tag landen. Dann wäre der Test zwar grün, aber wir würden in Produktion eine andere Version starten. Darum löse ich im Workflow den Tag für beide Dienste vor dem Staging-Deploy auf und gebe dieselben SHA-Tags an Produktion weiter.

## Was ein grüner Lauf nicht beweist

Ein grüner AWS-Lauf allein reicht mir trotzdem nicht als Freigabenachweis. Er zeigt, dass die Jobs durchgelaufen sind, aber ich will auch wissen, welche Version tatsächlich antwortet. Mein Review zu MS1 PR #10 war deshalb relevant: Der Health-Endpunkt zeigt jetzt die Version an. Beim nächsten Rollout würde ich für jeden Dienst die erwartete Version aus dem Deployment mit der gemeldeten Version in Staging vergleichen. Falls ein Dienst keine Version meldet, kann ich einen grünen Healthcheck nicht als Versionsnachweis zählen.

## Was ich beim nächsten Rollout anders mache

Ich würde Produktion erst freigeben, wenn beide Staging-Versionen mit den erwarteten übereinstimmen. Bei einer Abweichung würde ich die Freigabe stoppen und prüfen, ob der falsche Tag übergeben wurde oder noch ein alter Container läuft. Nach dem Produktionsdeploy würde ich denselben Vergleich wiederholen. Wenn dort die falsche Version läuft und sich das nicht direkt korrigieren lässt, würde ich auf die letzte bekannte funktionierende Version zurückrollen. Mein Fazit: Die festen Tags verhindern, dass sich das Ziel des Deployments unbemerkt ändert. Die Kontrolle am laufenden Dienst zeigt erst, ob wir dieses Ziel erreicht haben.

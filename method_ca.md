## Com es fa la projecció

Aquesta aplicació converteix una estimació de vot **estatal** en una projecció d'escons al Congrés dels Diputats (350 escons, 52 circumscripcions). És un model mecànic, no una predicció: respon a la pregunta *«si el vot estatal fos aquest i es mantingués el patró territorial de 2023, com quedarien els escons?»*

### 1. Estimació de vot estatal

- Les **enquestes** es llegeixen, en obrir l'aplicació, de la taula d'enquestes estatals que es manté a la [Viquipèdia en anglès](https://en.wikipedia.org/wiki/Opinion_polling_for_the_2026_Spanish_general_election). Només s'ofereixen les enquestes amb treball de camp acabat en els tres mesos (92 dies) fins a la vigília de les eleccions; les que tenen treball de camp el mateix dia de les eleccions (enquestes a peu d'urna) en queden fora. Se n'exclouen les reestimacions de dades del CIS publicades per altres empreses, i també les enquestes encarregades per un partit, que la taula recull amb el nom del partit. Electomanía publica una estimació setmanal contínua; només se n'utilitza l'última, de manera que compta com una empresa més. Si la pàgina no es pot llegir, l'aplicació recorre al [Poll of Polls de POLITICO Europe](https://www.politico.eu/europe-poll-of-polls/spain/), que recull menys enquestes.
- L'**estimació de tendència** (l'opció per defecte) respon a la pregunta *on és ara cada partit?* fent servir totes les enquestes del període, i no només les últimes. Per a cada partit s'ajusta una recta en el temps a les seves enquestes, amb dos refinaments. Cada empresa té el seu propi nivell, perquè algunes donen sistemàticament més o menys vot a un partit que d'altres; aquests nivells es restringeixen perquè la seva mitjana sigui zero, de manera que l'estimació és la d'una empresa mitjana i no depèn de quines empreses han publicat més recentment. I les enquestes recents pesen més: una enquesta compta la meitat per cada 7 dies d'antiguitat, de manera que una enquesta de fa dues setmanes compta una quarta part i una de fa un mes, aproximadament una vintena part. Les enquestes més antigues encara serveixen per a una cosa: indiquen al model com se situa habitualment cada empresa respecte a les altres. L'estimació és el valor de la recta en la data de l'enquesta més recent, de manera que segueix un partit que puja o baixa però no es projecta mai cap al futur. Un partit amb menys de 8 enquestes, o amb una recta que acaba fora del rang observat a les seves enquestes, pren la mitjana descrita a continuació. La pestanya **Enquestes** mostra com s'ha mogut cada partit des del 20 de setembre (les enquestes anteriors continuen entrant a l'ajust; simplement no es dibuixen): allà el mateix ajust es repeteix centrat en cada data, amb les enquestes d'abans i de després i la mateixa ponderació de 7 dies, de manera que la línia es pot corbar on un partit ha canviat de direcció. En l'última data només hi ha enquestes anteriors, i per tant la corba acaba exactament en l'estimació que es fa servir per als escons. Per a l'estimació mateixa no s'utilitza una línia corba, perquè el final d'una línia és la seva part menys fiable, i és on els ajustos corbs són més sensibles.
- La **mitjana** és la mitjana simple de l'**última enquesta de cada empresa** en aquest període, perquè les empreses que publiquen sovint no pesin més. Per a cada partit es calcula amb les enquestes que el publiquen. No té en compte les tendències, i una enquesta de fa tres mesos hi compta tant com una de la setmana passada.
- Quan una **enquesta concreta** no publica un partit (moltes ometen els partits d'àmbit no estatal), s'hi posa el valor de la mitjana dels tres mesos. La barra lateral indica quins valors s'han omplert així.
- **El meu escenari** substitueix l'enquesta pels percentatges que escriguis.
- Les candidatures que cap empresa publica (Nueva Canarias, UPL, Teruel Existe, Soria ¡Ya! i d'altres) mantenen el seu **percentatge estatal de 2023**. El que queda va a un grup residual d'«altres + vot en blanc», que no obté mai escons.
- **La CUP i Aliança Catalana** no es presenten a aquestes eleccions i no es modelen. Els vots de la CUP de 2023 formen part del grup residual.
- **Front Ampli** (Frente Amplio) és el nom amb què Sumar es presenta el 2026. Les enquestes que encara el recullen com a Sumar es llegeixen com a Front Ampli. La Viquipèdia recull les enquestes d'abans i de després de l'acord del Front Ampli en dues taules, que s'ajunten; a la segona, el Front Valencià (FV) se suma al Front Ampli, tal com abans Compromís s'incloïa a Sumar. La seva referència de 2023 i el seu perfil territorial són els de Sumar.
- **Compromís** va ser la candidatura de Sumar a Alacant, Castelló i València el 2023. Les enquestes recullen el Front Ampli i Compromís junts, de manera que la xifra conjunta es reparteix en proporció als seus vots de 2023. El 2026 la candidatura d'aquestes tres províncies és **Compromís-Front Valencià** (vegeu més avall).
- Una enquesta que no publica la mida de la mostra es tracta com si tingués **1.000 entrevistes**.

### 2. Del vot estatal a les províncies: swing proporcional

El punt de partida és el resultat de les eleccions generals de **juliol de 2023** a cada província (fitxers del Ministeri de l'Interior que hi ha en aquesta carpeta). Els vots provincials de 2023 de cada partit es multipliquen pel mateix factor a tot arreu —la raó entre el seu nou percentatge estatal i el de 2023—, de manera que un partit que es duplica al conjunt de l'Estat es duplica a totes les províncies on es va presentar i continua a zero on no ho va fer.

Aquest escalat, tot sol, deixa províncies que no sumen 100% i totals estatals que s'allunyen de l'enquesta. Per això la taula s'**ajusta iterativament** (*raking* o ajust proporcional iteratiu) fins que es compleixen dues condicions alhora: cada província conserva el seu pes de 2023 en el vot vàlid total, i el total estatal de cada partit coincideix amb l'objectiu. Se suposa, doncs, que les diferències de participació entre províncies es mantenen com el 2023.

Tres partits no fan servir el seu propi resultat de 2023 com a perfil territorial:

- **Podemos** es va presentar dins de Sumar el 2023, i per tant es distribueix com Sumar 2023.
- **SALF** no existia el 2023 i es distribueix com Vox 2023. És una aproximació poc fina; amb prop d'un 2% estatal gairebé no afecta els escons.
- **Adelante Andalucía** només es presenta a les vuit províncies andaluses. El seu percentatge estatal s'hi reparteix en proporció al seu resultat a les últimes eleccions andaluses (fitxer `data/aa_prior.csv`), i no rep vots enlloc més.

**On Podemos no es presenta sol.** Podemos i el Front Ampli es presenten per separat a la major part de l'Estat, amb tres excepcions. El model primer projecta Podemos a totes les províncies com qualsevol altre partit, i després en passa els vots allà on no té candidatura pròpia:

- **Catalunya** (Barcelona, Girona, Lleida, Tarragona): Podemos no s'hi presenta. Els seus vots es reparteixen **meitat per a ERC i meitat per al Front Ampli**. Aquest repartiment és fix.
- **Alacant, Castelló i València**: Compromís, el Front Ampli i Podemos es presenten junts com a **Compromís-Front Valencià**. La seva referència de 2023 és la candidatura de Sumar d'aquestes províncies (Compromís), i s'hi sumen els vots de Podemos.
- **Las Palmas i Santa Cruz de Tenerife**: el Front Ampli i Podemos es presenten junts com a **Unidad del Pueblo Canario**, i els vots de Podemos se sumen a la projecció del Front Ampli. A la taula estatal, aquesta candidatura es compta dins del Front Ampli.

Les candidatures conjuntes conserven tots els vots dels seus membres: ni atrauen votants nous ni en perden pel fet d'anar junts. Com que la xifra de Podemos a les enquestes es reparteix per tot l'Estat abans d'aquests passos, el seu percentatge estatal queda força per sota de l'enquesta, i els del Front Ampli, Compromís-Front Valencià i ERC per sobre. Si les empreses ja compten els votants catalans de Podemos en altres partits, el pas de Catalunya els mou dues vegades.

**UPN i PP a Navarra.** UPN i el PP es presenten en una sola llista a Navarra, l'única província on es presenta UPN. El model projecta tots dos per separat i després suma els vots d'UPN als del PP a Navarra, de manera que UPN no obté escons propis. A Navarra la llista conjunta es mostra com a **UPN-PP**; a la taula estatal es compta dins del PP. La seva referència de 2023 continua sent només el resultat del PP, de manera que la seva variació respecte a 2023 inclou els vots d'UPN.

### 3. Escons: D'Hondt a cada província

Els escons s'assignen amb la regla **D'Hondt** per separat a cada circumscripció, entre les candidatures amb almenys el **3% del vot vàlid** (vots en blanc inclosos) en aquella circumscripció. El nombre d'escons per província és el de 2023 amb els dos canvis de 2026: **Madrid 38 (+1)** i **Cadis 8 (−1)**. Aplicat al vot real de 2023 i al repartiment d'escons de 2023, el codi reprodueix exactament l'assignació oficial.

El mapa també es pot veure per **comunitats autònomes**: els seus escons i vots són la suma dels de les seves províncies, perquè els escons sempre es reparteixen província per província.

### 4. Incertesa: Monte Carlo

La projecció central és l'única execució sense soroll. Al seu voltant, l'aplicació simula les eleccions moltes vegades (1.000 per defecte) amb dues fonts d'error:

- **Error estatal.** El percentatge estatal de cada partit es torna a sortejar (en escala logit, i després es renormalitza a 100%). La variància té una part mostral, *p(1−p)/n*, on *n* és la mostra de l'enquesta (o la suma de mostres en el cas de la mitjana; cap en el teu propi escenari), i una part no mostral que reflecteix quant s'han equivocat les enquestes espanyoles més enllà de l'error mostral. El control lliscant fixa aquesta última com a desviació típica, en punts, per a un partit al 30% (2 punts per defecte); per a altres mides s'escala amb *√p(1−p)*. Per als partits molt petits, l'error relatiu es limita al 30%.
- **Error provincial.** Els partits no es mouen mai exactament en proporció a tot arreu. Cada cel·la província × partit de la taula de 2023 es multiplica per un soroll lognormal abans de l'ajust. La desviació típica per defecte, **12%**, s'ha estimat amb les dades d'aquesta carpeta: predir novembre de 2019 a partir d'abril de 2019, i juliol de 2023 a partir de novembre de 2019, amb aquest mateix mètode i el resultat estatal real, deixa errors provincials amb una desviació típica de 0,11–0,12 en escala logarítmica (al voltant de 0,10 per als partits per sobre del 20% i de 0,14 per als de menys del 10%).

Cada elecció simulada passa per D'Hondt. L'**interval del 90%** va del percentil 5 al 95 dels escons simulats, i les probabilitats (un escó en una província, una majoria per a un grup de partits) són la proporció de simulacions en què es dona el fet. La projecció central i la mitjana de les simulacions poden diferir en un o dos escons.

### Resultats del 29 de novembre i comparació amb les enquestes

- L'aplicació s'obre amb els **resultats**: l'escrutini provisional de la nit electoral publicat pel Ministeri de l'Interior. L'escrutini oficial hi afegeix el vot de l'estranger i encara pot canviar algun escó. Les candidatures territorials es compten amb el seu partit, com fa el Ministeri: el PSC i el PSN-PSOE amb el PSOE; Comuns-Front Ampli, Aramés-EU-MS i les altres candidatures territorials del Front Ampli amb el Front Ampli. Com a la projecció, UPN-PP es compta amb el PP en el total estatal i Unidad del Pueblo Canario amb el Front Ampli. Les candidatures sense escó que no són al model van a "altres + vot en blanc". Quan es mostra una projecció, la taula estatal i la de cada província comparen el vot i els escons projectats amb el resultat del 29 de novembre (columnes *vs. 29-N* i *29-N*) en lloc del 2023.
- La pestanya **Enquestes vs. resultat** compara cada enquesta amb el resultat estatal. L'error d'una enquesta per a un partit és la seva xifra menys el resultat, en punts del vot vàlid (vot en blanc inclòs). Perquè coincideixi amb el que publiquen les enquestes, el resultat del Front Ampli inclou Compromís-Front Valencià i Unidad del Pueblo Canario, i el del PP inclou UPN-PP; quan una enquesta dona una xifra separada per a UPN, se suma a la seva xifra del PP.
- L'**error total** d'una enquesta és la suma dels seus errors absoluts per al PP, el PSOE, Vox i el Front Ampli. Són els quatre partits que publiquen gairebé totes les enquestes, de manera que totes es mesuren sobre els mateixos partits; moltes enquestes ometen els més petits.
- El gràfic també mostra l'**estimació de tendència i la mitjana tal com estaven cada dia**, calculades amb les enquestes que havien acabat el treball de camp fins aleshores. La vigília de les eleccions són les xifres que va fer servir la projecció. La taula de sota recull l'última enquesta de cada empresa abans de les eleccions.

### El que el model no sap

- Suposa les **mateixes candidatures** que el 2023, tret dels canvis descrits més amunt (la separació Front Ampli / Podemos i les seves excepcions, SALF, Adelante Andalucía i l'absència de la CUP). No es modelen altres coalicions ni escissions.
- Els errors se sortegen de manera **independent** entre partits i províncies. Els errors reals estan correlacionats (un partit que supera les enquestes ho sol fer en regions senceres), de manera que els intervals dels blocs probablement són una mica massa estrets.
- Les enquestes estatals mesuren malament els **partits d'àmbit no estatal**: una diferència de 0,2 punts per a ERC, Junts, EH Bildu o el PNB mou diversos escons.
- El patró provincial dels **partits nous o que creixen de pressa** és la baula més feble: el swing proporcional dona a Vox els guanys més grans allà on ja era fort.
- L'**estimació de tendència** suposa que cada partit es mou en línia recta durant els tres mesos i que les empreses, de mitjana, l'encerten. Un canvi sobtat en els últims dies només es recull parcialment, i un biaix compartit per totes les empreses no es corregeix. La mitjana d'enquestes no es pondera per mida de mostra ni per data.

### Fitxers de dades

Els fitxers de dades d'aquesta aplicació es poden trobar en [JSON](https://jordi-munoz.github.io/eleccions-generals-2026/projection.json) i [CSV](https://jordi-munoz.github.io/eleccions-generals-2026/projection.csv).

Fonts: enquestes, [Viquipèdia](https://en.wikipedia.org/wiki/Opinion_polling_for_the_2026_Spanish_general_election), amb el [Poll of Polls de POLITICO Europe](https://www.politico.eu/europe-poll-of-polls/spain/) com a alternativa; resultats, Ministeri de l'Interior; mapa, `mapSpain` (les Canàries, desplaçades al costat de la península).

Autor: Jordi Muñoz, Universitat de Barcelona ([www.jordimunoz.cat](https://www.jordimunoz.cat)).

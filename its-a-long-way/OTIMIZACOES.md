# Otimizações do its-a-long-way

Fontes: documentação da Godot (Optimizing 3D performance e GPU optimization), medições no seu projeto e conhecimento geral. Nem todo item veio de pesquisa.

## Carros e malhas

1. Juntar peças paradas do carro por material — *feito agora*
2. Juntar também o carro trocado no menu — *feito agora*
3. Gerar LOD para a malha junta — *feito agora*
4. Manter rodas separadas para girar — *feito agora*
5. Saveiro com uma malha só na lataria — *feito agora*
6. Fusca e Kombi com formas simples — *feito agora*
7. Casas com uma malha por cor — *feito agora*
8. Borracharia com malha única compartilhada — *feito agora*
9. LOD mais agressivo no carro — *o jogo já tinha*
10. Limite de LOD em pixels — *o jogo já tinha*
11. Sombra do carro feita com duas caixas — *o jogo já tinha*
12. Carro detalhado não projeta sombra — *o jogo já tinha*
13. Reduzir o HB20 no Blender (Decimate) — *você faz no PC*
14. Reduzir o Mirage no Blender — *você faz no PC*
15. Apagar do HB20 as peças de outros modelos no arquivo — *você faz no PC*
16. Exportar carros sem interior que não aparece — *você faz no PC*
17. Guardar a malha junta em arquivo para trocar mais rápido — *dá para fazer depois*
18. LOD próprio para o personagem — *dá para fazer depois*

## Texturas e materiais

19. Limitar texturas de carros a 1024 — *feito agora*
20. Limitar texturas da natureza a 1024 — *feito agora*
21. Texturas de casa de 128 px com mipmaps — *feito agora*
22. Reaproveitar o mesmo material entre casas — *feito agora*
23. Casas sem reflexo especular — *feito agora*
24. Compressão VRAM na maioria das texturas — *o jogo já tinha*
25. Chão e plantas sem reflexo especular — *o jogo já tinha*
26. Folhas recortadas em vez de transparentes — *o jogo já tinha*
27. Conferir as 5 texturas com compressão sem perdas — *você faz no PC*
28. Remover texturas que o jogo não usa — *você faz no PC*
29. Apagar cópias repetidas da pasta natureza/glTF — *você faz no PC*
30. Apagar os .blend das texturas se não usar — *você faz no PC*
31. Juntar texturas pequenas num atlas — *dá para fazer depois*
32. Tirar normal map de objetos distantes — *dá para fazer depois*
33. Texturas 4K — *não vale a pena aqui*
34. Parallax no asfalto — *não vale a pena aqui*

## Sombras e luz

35. Uma só luz direcional — *o jogo já tinha*
36. Sombra dura — *o jogo já tinha*
37. Mapa de sombra 2048 — *o jogo já tinha*
38. Distância de sombra curta — *o jogo já tinha*
39. Opção para desligar sombras — *o jogo já tinha*
40. Vegetação sem sombra — *o jogo já tinha*
41. Borracharia e casas sem luzes próprias — *feito agora*
42. Faixas de LED do paredão sem cálculo de luz — *feito agora*
43. Faróis da placa sem cálculo de luz — *o jogo já tinha*
44. Sombra desligada no perfil Frio para casas — *dá para fazer depois*
45. Várias luzes dinâmicas — *não vale a pena aqui*
46. Iluminação global em tempo real — *não vale a pena aqui*
47. Lightmap em mundo gerado — *não vale a pena aqui*

## Visibilidade e mundo

48. Casas somem depois de 150 m — *feito agora*
49. Borracharia some depois de 120 m — *feito agora*
50. Letreiro some depois de 60 m — *feito agora*
51. Alcance por tipo de objeto — *o jogo já tinha*
52. Mundo em pedaços que nascem e somem — *o jogo já tinha*
53. Geração dividida em vários quadros — *o jogo já tinha*
54. Orçamento de 3 ms por quadro — *o jogo já tinha*
55. Vegetação com MultiMesh — *o jogo já tinha*
56. Malhas compartilhadas entre árvores — *o jogo já tinha*
57. Neblina escondendo o fim do mundo — *o jogo já tinha*
58. Montanhas simples ao fundo — *o jogo já tinha*
59. Corte automático do que está fora da câmera — *o jogo já tinha*
60. MultiMesh para postes de beira de estrada — *dá para fazer depois*
61. Reduzir vegetação ao redor da cidade — *dá para fazer depois*
62. Impostores para árvores muito longe — *dá para fazer depois*
63. Occlusion culling (estrada aberta) — *não vale a pena aqui*

## Processador e scripts

64. Pneu furado só confere os postos vizinhos — *feito agora*
65. Borracharia procurada 1 vez por segundo — *feito agora*
66. Paredão só anima quando visível — *feito agora*
67. Materiais de textura guardados em cache — *feito agora*
68. Malhas de casa criadas uma vez — *feito agora*
69. Aquecimento de shaders na abertura — *o jogo já tinha*
70. Velocímetro redesenha só quando muda — *o jogo já tinha*
71. Poucos corpos físicos no cenário — *o jogo já tinha*
72. Árvores com colisão só perto da estrada — *o jogo já tinha*
73. Trocar find_children repetido em leve.gd por sinal — *dá para fazer depois*
74. Atualizar placas só a cada meio segundo — *dá para fazer depois*
75. Desligar scripts de minijogos parados — *dá para fazer depois*
76. Reusar chunks em vez de apagar — *dá para fazer depois*
77. Mais tipos fixos nos scripts — *dá para fazer depois*
78. Medir com o Profiler do editor — *dá para fazer depois*
79. Reescrever tudo em C# — *não vale a pena aqui*
80. Threads para tudo — *não vale a pena aqui*

## Tela e GPU

81. Resolução 3D menor que a da tela — *o jogo já tinha*
82. Limite de 60 FPS — *o jogo já tinha*
83. 30 FPS na pausa e na capa — *o jogo já tinha*
84. Perfis Frio, Equilibrado, Liso e Bonito — *o jogo já tinha*
85. Contador de FPS — *o jogo já tinha*
86. Opção para ocultar o HUD — *o jogo já tinha*
87. Renderizador Compatibility — *o jogo já tinha*
88. Jogar em janela quando esquentar — *você faz no PC*
89. Usar o perfil Frio em dia quente — *você faz no PC*
90. Conferir se o jogo usa a MX230 — *você faz no PC*
91. Antisserrilhado MSAA 4x — *não vale a pena aqui*
92. Glow forte — *não vale a pena aqui*
93. SSAO e reflexos de tela — *não vale a pena aqui*
94. Desfoque de movimento — *não vale a pena aqui*

## Notebook e calor

95. Estado máximo do processador em 99% — *você faz no PC*
96. Limpar a saída de ar — *você faz no PC*
97. Base elevada — *você faz no PC*
98. Usar na tomada com plano equilibrado — *você faz no PC*
99. Fechar navegador enquanto testa — *você faz no PC*
100. Fechar o OpenCode enquanto joga — *você faz no PC*
101. Atualizar o driver da NVIDIA — *você faz no PC*
102. Trocar a pasta térmica com um técnico — *você faz no PC*
103. Tirar o projeto da sincronização do OneDrive — *você faz no PC*
104. Exportar o jogo para medir fora do editor — *você faz no PC*
105. Acompanhar temperatura com HWiNFO — *você faz no PC*
106. Não jogar sobre cama ou almofada — *você faz no PC*

## Arquivos e memória

107. Cache de importação menor (328 para 204 MB) — *feito agora*
108. Músicas em OGG menor — *você faz no PC*
109. Apagar carros que não usa — *você faz no PC*
110. Manter a pasta .godot fora do Git — *você faz no PC*
111. Usar Git LFS para arquivos grandes — *você faz no PC*
112. Apagar _medir_aabb.gd e _inspecionar_glb.gd se não usar — *você faz no PC*
113. Carregar carros em segundo plano — *dá para fazer depois*
114. Liberar o carro antigo da memória ao trocar — *dá para fazer depois*
115. Músicas tocadas em fluxo — *o jogo já tinha*

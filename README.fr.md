# vim-spacefind

[English](README.md) | Français

Trouver un fichier par son **nom** ou par son **contenu**, sans quitter Vim.

Pressez `<Space><Space>` : une boîte s'ouvre au milieu de l'écran. Tapez un
mot : les fichiers dont le nom contient ce mot apparaissent. Pressez `<C-g>` :
la liste montre alors les lignes des fichiers qui contiennent le mot. Pressez
`<Enter>` pour ouvrir le fichier.

![demo](assets/demo.gif)

- Marche avec **tous les Vim depuis 8.0.0000** : aucune fonction de Vim 8.1 ou
  plus. Vim 8.0 n'a pas de fenêtres popup : la boîte centrée est dessinée dans
  une page d'onglets temporaire et tout est remis en place à la fermeture.
  Testé sur Vim 8.0.0000 et sur le dernier Vim.
- Interface en **ASCII simple** : pas d'icônes ni de symboles spéciaux, donc
  correcte dans tous les terminaux, même anciens.
- **Aucune dépendance.** Il utilise `git`, `rg`, `find` ou `grep` quand ils
  existent, et sinon du pur Vim script (Windows compris).
- Petit : un seul fichier autoload, chargé seulement quand vous l'utilisez.

## Captures d'écran

| Mode fichiers | Mode grep |
| --- | --- |
| ![mode fichiers](assets/files.png) | ![mode grep](assets/grep.png) |

Dans Vim 8.0.0000, avec les couleurs par défaut :

![vim 8.0](assets/vim80.png)

## Installation

Le dépôt suit l'organisation habituelle des plugins : toutes les méthodes
conviennent.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-spacefind.git
```

Lancez ensuite `:Helptags` une fois pour créer les index de l'aide.

### Paquets natifs de Vim 8

Aucun gestionnaire de plugins n'est nécessaire (voir `:help packages`) :

```sh
mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack/plugins/start
git clone https://github.com/Alexiisgrd/vim-spacefind.git
vim -u NONE -c 'helptags vim-spacefind/doc' -c q
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'Alexiisgrd/vim-spacefind'
```

Puis `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-spacefind'
```

Puis `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-spacefind')
```

Puis `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-spacefind')
```

Puis `:call dein#install()`.

### À la main

Copiez `plugin/`, `autoload/` et `doc/` dans `~/.vim/` (ou `vimfiles\` sous
Windows), puis lancez `:helptags ~/.vim/doc`.

## Utilisation

| Touche ou commande      | Action                                        |
| ----------------------- | --------------------------------------------- |
| `<Space><Space>`        | ouvrir la boîte (mode normal)                 |
| `<Space><Space>`        | l'ouvrir avec le texte sélectionné (mode visuel) |
| `:SpaceFind [texte]`    | l'ouvrir en mode fichiers                     |
| `:SpaceGrep [texte]`    | l'ouvrir en mode grep                         |

Dans la boîte :

| Touche                     | Action                                  |
| -------------------------- | --------------------------------------- |
| `<C-g>` ou `<Tab>`         | passer du mode fichiers au mode grep et retour |
| `<C-j>` `<C-n>` `<Down>`   | résultat suivant                        |
| `<C-k>` `<C-p>` `<Up>`     | résultat précédent                      |
| `<CR>`                     | ouvrir le fichier                       |
| `<C-x>` ou `<C-s>`         | l'ouvrir dans une fenêtre horizontale   |
| `<C-v>`                    | l'ouvrir dans une fenêtre verticale     |
| `<C-t>`                    | l'ouvrir dans un nouvel onglet          |
| `<BS>` / `<C-w>` / `<C-u>` | effacer un caractère / un mot / tout    |
| `<Esc>` ou `<C-c>`         | fermer                                  |

Comment les résultats sont trouvés :

- Le **mode fichiers** compare le chemin de chaque fichier sous le dossier
  courant. Plusieurs mots séparés par des espaces doivent tous correspondre.
  Les fichiers dont le *nom* contient le mot viennent d'abord.
- Le **mode grep** cherche le mot en texte simple dans les fichiers et montre
  `chemin:ligne: texte`. Ouvrir un résultat place le curseur sur le mot.
- La recherche ignore la casse sauf si elle contient une majuscule.
- Dans un dépôt Git, les fichiers ignorés par `.gitignore` sont sautés.

## Configuration

```vim
" Vos propres touches à la place de <Space><Space>.
let g:spacefind_no_mappings = 1
nmap <Leader>f <Plug>(spacefind)
nmap <Leader>g <Plug>(spacefind-grep)

let g:spacefind_height = 15                  " nombre de lignes de résultats
let g:spacefind_background = 0               " pas de texte estompé derrière
let g:spacefind_smartcase = 0                " toujours ignorer la casse
let g:spacefind_ignore = ['.git', 'build']   " dossiers à sauter
let g:spacefind_grep_min_chars = 3           " grep à partir de 3 caractères

" D'autres outils. 'internal' veut dire pur Vim script.
let g:spacefind_file_command = 'fd --type f'
let g:spacefind_grep_command = 'ag --nocolor --vimgrep -Q %s'
```

Toutes les options et les groupes de coloration sont décrits dans `:help
spacefind@fr`.

## Lancer les tests

```sh
test/run.sh                 # avec le vim de votre PATH
test/run.sh /path/to/vim    # avec un autre Vim, par exemple un Vim 8.0.0000
```

## Licence

MIT, voir [LICENSE](LICENSE).

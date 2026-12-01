# game/init_game.sh — 每局初始化（重置玩家状态、清理所有对象）
declare -gA _STRAFE_LOADED
(( _STRAFE_LOADED[init_game]++ )) && return 0
. "$STRAFE_LIB_HOME/xo.sh"
. "$STRAFE_PROJ_DIR/config/const.sh"
. "$STRAFE_PROJ_DIR/config/art.sh"
. "$STRAFE_PROJ_DIR/config/globals.sh"
. "$STRAFE_PROJ_DIR/classes/base_types.sh"

init_game () {
    OBJ_player[x]=$(( SCREEN_W / 2 ))
    OBJ_player[y]=$(( SCREEN_H - 2 ))
    OBJ_player[hp]=${OBJ_player[maxhp]:-20}
    OBJ_player[score]=0
    OBJ_player[bombs]=0
    OBJ_player[t2]=0
    OBJ_player[t3]=0
    OBJ_player[t4]=0
    OBJ_player[t5]=0
    OBJ_player[mt]=0
    OBJ_player[lanes]=0
    OBJ_player[lanes_side]=0
    OBJ_player[lt]=0
    OBJ_player[shield]=0
    OBJ_player[st]=0
    OBJ_player[blink]=0
    OBJ_player[ram_cd]=0
    OBJ_player[prev_shield]=0
    OBJ_player[art]=${OBJ_player[base_art]}
    OBJ_player[al]=${OBJ_player[base_al]:-1}

    # ---- 本局武器：默认 tier0 + 每档随机抽一个 tier2..5 ----
    # 先清掉上一局留下的具名武器对象
    local _wi _wn
    for _wi in 1 2 3 4 5 ; do
        _wn="OBJ_wpn$_wi"
        [[ -n "${XO_OBJ_POOL[$_wn]+_}" ]] && xo_obj_bury "$_wn"
    done

    # 默认子弹（tier 0，独立于 1..5 号库，不参与随机）
    xo_obj_born_named OBJ_wpn1 BulletTypeDefault || return 1
    OBJ_player[w1]=$REPLY
    OBJ_player[bullet]=$REPLY

    # tier 2..5：每档从自己的库里随机抽一个类，组成本局可掉落的 4 种武器
    local _tier _cls _libname _n
    for _tier in 2 3 4 5 ; do
        _libname="BULLET_LIB_$_tier"
        local -n _lib=$_libname
        _n=${#_lib[@]}
        if (( _n == 0 )) ; then
            unset -n _lib
            die ERR "BULLET_LIB_$_tier is empty"
            return 1
        fi
        _cls=${_lib[RANDOM % _n]}
        unset -n _lib
        xo_obj_born_named "OBJ_wpn$_tier" "$_cls" || return 1
        OBJ_player["w$_tier"]=$REPLY
    done
    local b e d eb m w
    for b in "${BULLETS[@]}" ; do [[ -n "${XO_OBJ_POOL[$b]+_}" ]] && xo_obj_bury "$b" ; done
    for e in "${ENEMIES[@]}" ; do [[ -n "${XO_OBJ_POOL[$e]+_}" ]] && xo_obj_bury "$e" ; done
    for d in "${DROPS[@]}" ; do [[ -n "${XO_OBJ_POOL[$d]+_}" ]] && xo_obj_bury "$d" ; done
    for m in "${MISSILES[@]}" ; do [[ -n "${XO_OBJ_POOL[$m]+_}" ]] && xo_obj_bury "$m" ; done
    for w in "${WORDS[@]}" ; do [[ -n "${XO_OBJ_POOL[$w]+_}" ]] && xo_obj_bury "$w" ; done
    BULLETS=() ENEMIES=() DROPS=() MISSILES=() MISSILE_TRAIL_CLEAR=()
    eb_reset
    BOMB_FX_POS=() HIT_FX=() BOSS_DEATH_POS=() BOSS_DEATH_PREV=() BOSS_DEATH_CELLS=() CLEAR_BATCH=() WORDS=()
    BOSS_DEATH_TICK=0
    BOSS_DEATH_STYLE=0
    BOSS_DEATH_CX=0
    BOSS_DEATH_CY=0
    BOSS_DEATH_WAVE=0
    CLEAR_BANNER_TICK=0
    CLEAR_BANNER_FRAME=0
    CLEAR_BANNER_TEXT=''

    G_FIRE_CD=0
    G_MISSILE_CD=0
    G_MISSILE_SIDE=0
    G_INV=0
    G_ENEMY_TICK=0
    G_DROP_TICK=0
    G_WORD_TICK=0
    G_B_DRY=0
    G_BOSS_DRY=0
    G_DX=0
    G_DY=0
    G_WANT_BOMB=0
    G_FREE_BOMB=0
    G_GAME_OVER=0
    G_RUN_TICKS=0
    G_LAST_ESCAPE_TICK=0
    G_LAST_ACE_TICK=0
    # 扫描电网：换局时清空所有槽。WV_LAST_Y 不在这里抹：交给渲染器擦完最后一行
    # （直接清 -1 会把残影留在屏幕上）。
    _wave_clear_all
    G_KILLS=0
    G_BOSS_KILLS=0

    # 同步 prev = cur（避免首帧擦 (0,0)）
    local _sync_obj
    for _sync_obj in "OBJ_player" "${BULLETS[@]}" "${MISSILES[@]}" \
                     "${ENEMIES[@]}" "${DROPS[@]}" "${WORDS[@]}" ; do
        [[ -n "$_sync_obj" && -n "${XO_OBJ_POOL[$_sync_obj]+_}" ]] || continue
        local -n _so=$_sync_obj
        if [[ -n "${_so[x]+_}" ]] ; then
            _so[prev_x]=${_so[x]}
            _so[prev_y]=${_so[y]}
        fi
        if [[ -n "${_so[shield]+_}" ]] ; then
            _so[prev_shield]=${_so[shield]}
        fi
        if [[ -n "${_so[art]+_}" && -n "${_so[al]+_}" ]] ; then
            _so[prev_art]=${_so[art]}
            _so[prev_al]=${_so[al]}
        fi
        unset -n _so
    done
}

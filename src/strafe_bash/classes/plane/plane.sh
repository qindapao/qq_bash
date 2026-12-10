# classes/plane/plane.sh — Plane（玩家飞机）
declare -gA _STRAFE_LOADED
(( _STRAFE_LOADED[plane]++ )) && return 0
. "$STRAFE_LIB_HOME/xo.sh"
. "$STRAFE_LIB_HOME/data.sh"
. "$STRAFE_PROJ_DIR/config/const.sh"
. "$STRAFE_PROJ_DIR/config/art.sh"
. "$STRAFE_PROJ_DIR/config/globals.sh"
. "$STRAFE_PROJ_DIR/classes/base_types.sh"
. "$STRAFE_PROJ_DIR/classes/plane/plane_helpers.sh"
. "$STRAFE_PROJ_DIR/classes/plane/mixin_blink.sh"
. "$STRAFE_PROJ_DIR/classes/plane/mixin_long_blink.sh"
. "$STRAFE_PROJ_DIR/classes/plane/mixin_ram.sh"
. "$STRAFE_PROJ_DIR/classes/projectiles/bullet.sh"


# 类变量和方法声明
declare -gA XO_CLASS_FLAT_OBJ_VARS XO_CLASS_METHODS
XO_CLASS_FLAT_OBJ_VARS[PlaneObj]=1
XO_CLASS_METHODS[Plane]='born use_skill retire move fire'
XO_CLASS_METHODS[Plane]+=' slow_add slow_remove slow_tick'


declare -gA PlaneObj=(
    [{CLS}$X]='Plane'
    [{SUP}$X]='Entity'
    [{MIX}$X]='M_Blink'
    # 位置（判定的点就是 x,y 这一格）
    [x]='0'
    [y]='0'
    # 机体包围盒（拾取/撞击判定用）
    [w]='3'
    [h]='2'
    # 当前立绘 / 无护盾立绘 / 护盾立绘
    [art]=''
    [base_art]=''
    [shield_art]=''
    # 立绘左右余量：立绘比机体宽时，按它把 art 居中画
    [al]='1'
    [base_al]='1'
    [shield_al]='3'
    # 护盾包围盒（shield_top=-1 表示护盾顶在机身上方一行）
    [shield_w]='7'
    [shield_h]='3'
    [shield_top]='-1'
    # 最大血量（各机型覆盖：20/30/15/40）
    [maxhp]='20'
    # 击杀得分倍率（百分比）：机型差异项
    [score_pct]='100'
    # 弹速加成 / 射速加成（cd 为负表示更快）
    [spd_delta]='0'
    [cd_delta]='0'
    # 1 = 激光不受 spd_delta 影响（保持能量武器手感）
    [laser_exempt]='0'
    # 预留的机型技能名（当前未使用）
    [skill]=''
    # 当前血量 / 累计得分
    [hp]='20'
    [score]='0'
    # 单字符符号（立绘走 art，仅调试用）
    [symbol]='^'
    # 当前武器对象句柄（指向下面 w1..w5 之一）
    [bullet]=''
    # 各档武器对象句柄：w1=默认弹，w2..w5=可掉落的四档
    [w1]=''
    [w2]=''
    [w3]=''
    [w4]=''
    [w5]=''
    # 炸弹库存（上限 5）
    [bombs]='0'
    # 各档武器剩余时间（tick）：归零就退回默认弹
    [t2]='0'
    [t3]='0'
    [t4]='0'
    [t5]='0'
    # 追踪导弹剩余时间
    [mt]='0'
    # 额外弹道数（0..4）：越多单次发射的子弹越多
    [lanes]='0'
    # lanes 为奇数时的左右偏好（0=左 1=右）
    [lanes_side]='0'
    # 弹道加成剩余时间
    [lt]='0'
    # 护盾状态（0/1）
    [shield]='0'
    # 护盾剩余时间
    [st]='0'
    # 受伤闪烁（无敌）剩余 tick
    [blink]='0'
    # 撞击能力冷却
    [ram_cd]='0'
    # 上一帧的立绘/余量/护盾状态：渲染擦除上一帧时用
    [prev_art]=''
    [prev_al]='1'
    [prev_shield]='0'
    # 对象级动态能力列表（当前玩家侧未使用，预留给掉落式能力）
    [{OBJMIX}$X]=''
    # 弹速百分比：所有减速来源里最强的一个；100=正常
    [spd_pct]='100'
    # 减速剩余 tick：所有来源里最长的剩余时间
    [slow]='0'
    # 减速来源表：owned ASSOC dataclass，key=来源 Boss 句柄，value="pct ttl"
    [slow_sources]=''
)

# 根据来源表重算有效减速：强度取最小 pct，持续时间取最大 ttl。
_plane_slow_recompute () {
    local -n _psr_self=$1
    local _psr_h=${_psr_self[slow_sources]}
    local -i _psr_pct=100 _psr_ttl=0 _psr_p _psr_t
    local _psr_k

    if [[ -n "$_psr_h" ]] && xo_data_is_live "$_psr_h" ; then
        local -n _psr_src=$_psr_h
        for _psr_k in "${!_psr_src[@]}" ; do
            read -r _psr_p _psr_t <<< "${_psr_src[$_psr_k]}"
            (( _psr_p < _psr_pct )) && _psr_pct=$_psr_p
            (( _psr_t > _psr_ttl )) && _psr_ttl=$_psr_t
        done
    fi

    _psr_self[spd_pct]=$_psr_pct
    _psr_self[slow]=$_psr_ttl
}

# 确保 Plane 持有自己的来源表；只在 born/异常恢复路径调用。
_plane_slow_ensure () {
    local -n _pse_self=$1
    local _pse_h=${_pse_self[slow_sources]}
    if [[ -n "$_pse_h" ]] && xo_data_is_live "$_pse_h" ; then
        return 0
    fi
    xo_data_born_assoc || return 1
    _pse_self[slow_sources]=$REPLY
    return 0
}

Plane_born () {
    local -n self=$1
    local _base _shield
    case "${self["{CLS}$X"]}" in
        PlaneHornet) _base=$PLANE_ART_HORNET ; _shield=$PLANE_ART_SHIELD_HORNET ;;
        PlaneEagle)  _base=$PLANE_ART_EAGLE  ; _shield=$PLANE_ART_SHIELD_EAGLE  ;;
        PlaneIl2)    _base=$PLANE_ART_IL2    ; _shield=$PLANE_ART_SHIELD_IL2    ;;
        *)           _base=$PLANE_ART_BASE   ; _shield=$PLANE_ART_SHIELD       ;;
    esac
    self[base_art]=$_base \
    self[shield_art]=$_shield \
    self[art]=$_base \
    self[x]=$(( SCREEN_W / 2 )) \
    self[y]=$(( SCREEN_H - 2 )) \
    self[al]=${self[base_al]:-1} \
    self[shield]=0 \
    self[st]=0 \
    self[prev_art]=$_base \
    self[prev_al]=${self[base_al]:-1} \
    self[prev_shield]=0 \
    self[hp]=${self[maxhp]:-20} \
    self[spd_pct]=100 \
    self[slow]=0
    _plane_slow_ensure "$1" || return 1
}

# 添加/刷新一个减速来源；pct 越小越强，ttl 取最长。
Plane_slow_add () {
    local -n self=$1
    local source=$2
    local -i pct=$3 ttl=$4
    local _old_pct=100 _old_ttl=0

    [[ -n "$source" ]] || return 0
    (( pct < 1 )) && pct=1
    (( pct > 100 )) && pct=100
    (( ttl < 0 )) && ttl=0
    _plane_slow_ensure "$1" || return 1

    local -n src=${self[slow_sources]}
    if [[ -n "${src[$source]+_}" ]] ; then
        read -r _old_pct _old_ttl <<< "${src[$source]}"
    fi
    (( pct < _old_pct )) && _old_pct=$pct
    (( ttl > _old_ttl )) && _old_ttl=$ttl
    src[$source]="$_old_pct $_old_ttl"
    _plane_slow_recompute "$1"
    return 0
}

# 移除一个来源；其他 Boss 的减速仍然保留。
Plane_slow_remove () {
    local -n self=$1
    local source=$2
    local h=${self[slow_sources]}

    [[ -n "$source" && -n "$h" ]] || return 0
    xo_data_is_live "$h" || return 0
    local -n src=$h
    [[ -n "${src[$source]+_}" ]] && unset -v 'src[$source]'
    _plane_slow_recompute "$1"
    return 0
}

# 每 tick 递减每个来源的 ttl；过期来源删除后重算。
Plane_slow_tick () {
    local -n self=$1
    local h=${self[slow_sources]}
    local _k _p _t

    [[ -n "$h" ]] && xo_data_is_live "$h" || return 0
    local -n src=$h
    for _k in "${!src[@]}" ; do
        read -r _p _t <<< "${src[$_k]}"
        ((_t--))
        if (( _t <= 0 )) ; then
            unset -v 'src[$_k]'
        else
            src[$_k]="$_p $_t"
        fi
    done
    _plane_slow_recompute "$1"
    return 0
}
Plane_use_skill () {
    # 预留接口：具体机型以后覆盖这个方法。
    :
}
Plane_retire () {
    Entity_retire "$1"
    local -n self=$1
    local i wpn _ss=${self[slow_sources]}
    if [[ -n "$_ss" ]] && xo_data_is_live "$_ss" ; then
        xo_data_bury "$_ss"
    fi
    self[slow_sources]=''
    for i in 1 2 3 4 5 ; do
        wpn=${self["w$i"]}
        [[ -n "$wpn" && -n "${XO_OBJ_POOL[$wpn]+_}" ]] && xo_obj_bury "$wpn"
    done
}
Plane_move () {
    local -n self=$1
    local dx=${2:-0} dy=${3:-0}
    local _al=${self[al]:-1}
    local _sh=${self[shield]:-0}
    local x=$(( ${self[x]} + dx ))
    local y=$(( ${self[y]} + dy ))
    local _minx=$(( _al + 2 ))
    local _maxx=$(( SCREEN_W - _al - 2 ))
    (( x < _minx )) && x=$_minx
    (( x > _maxx )) && x=$_maxx
    local _miny=$GAME_TOP
    (( _sh )) && _miny=$(( GAME_TOP + 1 ))
    (( y < _miny )) && y=$_miny
    (( y > SCREEN_H - 2 )) && y=$(( SCREEN_H - 2 ))
    self[x]=$x \
    self[y]=$y
}
Plane_fire () {
    local -n self=$1
    local wpn=${self[bullet]}
    if [[ -z "$wpn" || -z "${XO_OBJ_POOL[$wpn]+_}" ]] ; then
        G_FIRE_CD=6
        return 0
    fi

    # 当前武器的 8 方向字符 / 伤害 / 射速 / 弹速
    local -n w=$wpn
    local dmg=${w[damage]:-1} \
          cd=${w[cd]:-6} \
          spd=${w[spd]:-1} \
          _laser=${w[laser]:-0}
    local su=${w[u]:-.}
    local sul=${w[ul]:-$su} \
          sur=${w[ur]:-$su} \
          sl=${w[l]:-$su} \
          sr=${w[r]:-$su}

    local -i _sdelta=${self[spd_delta]:-0} \
             _cddelta=${self[cd_delta]:-0} \
             _lex=${self[laser_exempt]:-0}
    (( _laser && _lex )) && _sdelta=0

    # 敌方减速：既降弹速（命中延迟），也压射速 —— 只降弹速的话 DPS 一点不变，
    # 玩家只会觉得"手感变钝"，不会觉得被削弱。
    local -i _spct=${self[spd_pct]:-100}
    spd=$(( spd + _sdelta ))
    if (( _spct < 100 )) ; then
        spd=$(( spd * _spct / 100 ))
    fi
    (( spd < 1 )) && spd=1

    cd=$(( cd + _cddelta ))
    (( cd < 0 )) && cd=0
    if (( _spct < 100 )) ; then
        cd=$(( cd * BOSS_BUFF_SLOW_CD_PCT / 100 ))
        (( cd < 1 )) && cd=1
    fi
    G_FIRE_CD=$cd

    if (( ${#BULLETS[@]} >= PLAYER_BULLET_LIMIT )) ; then
        return 0
    fi

    local _fx=${self[x]} \
          _fy=$(( ${self[y]} - 1 )) \
          _lanes=${self[lanes]:-0} \
          _side=${self[lanes_side]:-0}
    local -i _up=$(( -spd )) _left=$(( -spd )) _right=$spd

    # 量子能量武器只有一道：不按 lanes 分裂成多颗子弹，而是把 lanes+1 作为威力（1..5）。
    # 符号统一用 |：T/F/P/Y 跟威力没有直观对应，玩家学不会。
    # 威力改用「颜色」表达（白→橙→绿→紫→红），相邻等级色相差别大，一眼能分清。
    if (( _laser )) ; then
        local -i _power=$(( _lanes + 1 ))
        (( _power > 5 )) && _power=5
        local _lclr=''
        case "$_power" in
            2) _lclr=$C_CYAN ;;
            3) _lclr=$C_GREEN ;;
            4) _lclr=$C_PURPLE ;;
            # 最高档红 + 加粗：不用蓝色——终端里蓝色偏暗，排在紫后面像降级
            5) _lclr="${C_BOLD}${C_RED}" ;;
        esac
        xo_obj_hire Bullet "$_fx" "$_fy" '|' "$_power" 0 "$_up"
        local _nbid=$REPLY
        if [[ -n "$_lclr" ]] ; then
            local -n _nbref=$_nbid
            _nbref[color]=$_lclr
            # 出生时拼的 glyph 用的是默认色，这里换成激光色并把出生格重写一遍
            _nbref[glyph]="$_lclr${_nbref[symbol]}$C_RESET"
            local -i _lfi=$(( (_fy - 1) * FB_W + (_fx - 1) ))
            FB_CELL[_lfi]=${_nbref[glyph]} FB_OWNER[_lfi]=$_nbid FB_DIRTY+=("$_lfi")
        fi
        BULLETS+=("$_nbid")
        return 0
    fi

    # 正中：向上
    xo_obj_hire Bullet "$_fx" "$_fy" "$su" "$dmg" 0 "$_up"
    BULLETS+=("$REPLY")

    if (( _lanes >= 1 )) ; then
        local _do_l=0 _do_r=0
        if (( _lanes == 1 )) ; then
            if (( _side == 0 )) ; then _do_l=1 ; else _do_r=1 ; fi
        else
            _do_l=1 ; _do_r=1
        fi
        if (( _do_l )) ; then
            # 左上：用该武器的 {ul} 字符
            xo_obj_hire Bullet "$_fx" "$_fy" "$sul" "$dmg" "$_left" "$_up"
            BULLETS+=("$REPLY")
        fi
        if (( _do_r )) ; then
            # 右上：用该武器的 {ur} 字符
            xo_obj_hire Bullet "$_fx" "$_fy" "$sur" "$dmg" "$_right" "$_up"
            BULLETS+=("$REPLY")
        fi
    fi

    if (( _lanes >= 3 )) ; then
        local _do_ol=0 _do_or=0
        if (( _lanes == 3 )) ; then
            if (( _side == 0 )) ; then _do_ol=1 ; else _do_or=1 ; fi
        else
            _do_ol=1 ; _do_or=1
        fi
        if (( _do_ol )) ; then
            # 左侧：用该武器的 {l} 字符
            local _lox=$(( _fx - 2 ))
            (( _lox < 2 )) && _lox=2
            xo_obj_hire Bullet "$_lox" "$_fy" "$sl" "$dmg" "$_left" 0
            BULLETS+=("$REPLY")
        fi
        if (( _do_or )) ; then
            # 右侧：用该武器的 {r} 字符
            local _rox=$(( _fx + 2 ))
            (( _rox > SCREEN_W - 2 )) && _rox=$(( SCREEN_W - 2 ))
            xo_obj_hire Bullet "$_rox" "$_fy" "$sr" "$dmg" "$_right" 0
            BULLETS+=("$REPLY")
        fi
    fi
}

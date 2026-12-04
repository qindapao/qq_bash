# classes/projectiles/missile.sh — Missile
declare -gA _STRAFE_LOADED
(( _STRAFE_LOADED[missile]++ )) && return 0
. "$STRAFE_LIB_HOME/xo.sh"
. "$STRAFE_PROJ_DIR/config/const.sh"
. "$STRAFE_PROJ_DIR/classes/base_types.sh"

# 类变量和方法声明
declare -gA XO_CLASS_FLAT_OBJ_VARS XO_CLASS_METHODS
XO_CLASS_FLAT_OBJ_VARS[MissileObj]=1
XO_CLASS_METHODS[Missile]='born move'

declare -gA MissileObj=(
    [{CLS}$X]='Missile'
    [{SUP}$X]='Entity'
    [{MIX}$X]=''
    # 位置（每 tick 朝最近敌人方向走一格）
    [x]='0'
    [y]='0'
    # 符号：按方向显示 ^ v < >
    [symbol]='^'
    # 单发伤害（由装备等级决定，默认 2）
    [damage]='2'
    # 追踪方向（vx/vy 取值 -1/0/1）
    [vx]='0'
    [vy]='-1'
    # 上一个尾迹点：渲染时在身后补一个 '.'，形成一条会拐弯的轨迹
    # -1 表示还没有尾迹（刚出生）
    [prev_trail_x]='-1'
    [prev_trail_y]='-1'
)
Missile_born () {
    local -n self=$1
    self[x]=$2 self[y]=$3 self[damage]=${4:-2} \
    self[vx]=0 self[vy]=-1 self[symbol]='^' \
    self[prev_trail_x]=-1 self[prev_trail_y]=-1
}

# 易变字段（复用前要恢复）：只有渲染写入的位置句柄。
# prev_trail_x/y 由 _born 重设成 -1，所以不用列。
# 类文件无法假定 xo.sh 先于自己 source，重复声明是幂等的。
declare -gA XO_RESET_FIELDS
XO_RESET_FIELDS[Missile]='prev_x prev_y'

Missile_move () {
    local -n self=$1
    local -i x=${self[x]} y=${self[y]}
    local -i vx=0 vy=-1
    local _e _ex _ey _dx _dy _d _best=999999

    # 跟踪算法（贪心，每 tick 只走一格）：
    #
    #   1. 扫描 ENEMIES，用 |dx| + |dy| 找最近的敌机
    #   2. 横向/纵向各取符号，得到下一格方向
    #   3. 没有敌机时保持 (vx,vy)=(0,-1)，继续向上
    #
    #   目标在上方：        目标在右下：
    #        E                  M  →  E
    #        ↑                     ↘
    #        M
    #
    # 这不是寻路，只是“朝目标直走”；目标横向移动时可能绕圈。
    # 对 30Hz 的小地图来说，简单、便宜，而且视觉上足够像跟踪。
    for _e in "${ENEMIES[@]}" ; do
        [[ -n "$_e" && -n "${XO_OBJ_POOL[$_e]+_}" ]] || continue
        local -n _me=$_e
        _ex=${_me[x]} ; _ey=${_me[y]}
        (( _dx = _ex - x, _dy = _ey - y, 1 ))
        (( _dx < 0 )) && _dx=$(( -_dx ))
        (( _dy < 0 )) && _dy=$(( -_dy ))
        _d=$(( _dx + _dy ))
        if (( _d < _best )) ; then
            _best=$_d
            if (( _ex < x )) ; then vx=-1
            elif (( _ex > x )) ; then vx=1
            else vx=0 ; fi
            if (( _ey < y )) ; then vy=-1
            elif (( _ey > y )) ; then vy=1
            else vy=0 ; fi
        fi
    done

    self[vx]=$vx self[vy]=$vy \
         self[x]=$(( x + vx )) self[y]=$(( y + vy ))
    if (( vy < 0 )) ; then self[symbol]='^'
    elif (( vy > 0 )) ; then self[symbol]='v'
    elif (( vx < 0 )) ; then self[symbol]='<'
    elif (( vx > 0 )) ; then self[symbol]='>'
    fi
    (( ${self[x]} < 2 )) && return 1
    (( ${self[x]} > SCREEN_W - 2 )) && return 1
    (( ${self[y]} < GAME_TOP )) && return 1
    (( ${self[y]} >= SCREEN_H - 1 )) && return 1
    return 0
}

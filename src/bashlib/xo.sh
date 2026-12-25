declare -gA _BASHLIB_IMPORTED
((_BASHLIB_IMPORTED[xo]++)) && return 0

. "${BASH_SOURCE[0]%/*}/x.sh" || return 1

#-------------------------------------------------------------------------------

# ==============================================================================
# 【当前已实现】
#   - 类对象字符串缓存：${cls}ObjStr，born 时避免重新序列化
#   - 具名对象：xo_obj_born_named，固定句柄如 OBJ_plane / OBJ_canvas
#   - Mixin 方法注入：见下方【Mixin 使用说明】
# ==============================================================================

# ==============================================================================
# 【框架保留名（用户变量禁止使用）】
#
#   变量名后缀：
#     *StaticTemplate   树类（FLT=0）的模板变量名后缀；扁平类禁止使用
#     *Obj              类对象数组：扁平类的唯一定义方式（元键带 $X，用户字段裸键）
#                       用户自定义普通变量不要用这两个后缀：`xo_init 1` 的
#                       注册校验会扫描变量名（正常 init 走手工注册表，不扫描）
#
#   类对象变量名（由 ${类名} 推导）：
#     ${类名}Obj        类对象（扁平类：直接定义；树类：由模板构建）
#     ${类名}ObjStr     类对象 KV 字符串缓存（born 时加速用）
#                       用户变量不要用这两个名字，会被框架覆盖
#
#   对象句柄：
#     OBJ_数字          自动分配句柄，如 OBJ_11，由 XO_OBJ_SEQ 递增
#     OBJ_字母开头       具名句柄，如 OBJ_plane，由 xo_obj_born_named 分配
#     整个 OBJ_ 前缀是框架保留的，用户变量不要以 OBJ_ 开头
#
#   函数名前缀：
#     类名_方法名       公共方法
#     类名__方法名      私有方法（双下划线）
#     M_Mixin名_方法名  Mixin 公共方法
#     M_Mixin名__方法名 Mixin 私有方法
#     common_*          公共行为函数（手写转发的实现）
#     xo_* / _xo_*      xo 框架内部函数
#     x_* / _x_*        x 框架内部函数
# ==============================================================================
# 扁平类设计：
# 
# $X和大括号在游戏中或者类似的不需要嵌套结构的代码中现在完全是噪音。
# 
# 可以这样。大写字母公共键不剥离。保持API兼容。用户键可剥离。所以base类的键必须
# 只能有大写键。
# 
# 然后扁平类的父类一定是扁平类。
# 
# Base上面可以做个BaseX。这样就有自己的打印函数。这样挺好。所有X树对象继承于它。
# 而非X树对象直接继承Base。
# BaseX只实现自己的打印函数。
# 
# 这样打印函数也就可以统一了。
# 
# 扁平类只保留Base的字段其他全部剥离。
# 
# FLT 标识为1。
# 
# 扁平类和树类能力Mixin可以公用，也可以分开，取决于Mixin的实现，如果Mixin支持两
# 种键名格式那么就可以公共，
# 如果只支持扁平或者树的键的格式，那么就只能支持特定的。
# 在Mixin的 {REQUIRES} => blink 字段中，申明下当前的Mixin是全支持还是只支持特性
# 的类 FLT=1 表示当前的Mixin只支持扁平类，FLT=0 表示当前的Mixin只支持树类，如果
# 没有写，那么证明当前的同时支持树和扁平类，那么Mixin的实现内部就要自己处理这两
# 类键的差异。
#
# 【Mixin 扁平声明约定 —— 强制】
# 写法固定成下面这样，FLT 必须是 {REQUIRES} 的第一个 token：
#     {REQUIRES} => FLT=1 bi_cd inv_cd      # 只支持扁平类，后面跟依赖字段
#     {REQUIRES} => FLT=0                   # 只支持树类
#     {REQUIRES} => hp maxhp                # 不写 FLT = 树/扁平都支持
# 规则：
#   1) FLT 只能写在第一位，其它依赖字段跟在它后面（空格分隔）。位置不能变。
#   2) FLT=1 → 只支持扁平类；FLT=0 → 只支持树类；框架会拒绝不匹配的组合。
#   3) 不写 FLT → 默认两种都支持；此时 Mixin 的实现必须自己兼容两种键：
#      读字段要么同时处理 self[x] 和 self["{x}$X"]，要么通过框架访问器；
#      只按一种键写，在另一种类上会静默读到空值。
#   4) 框架用 token 边界 regex 判断（(^|空白)FLT=1(空白|$)），所以 FLT 后面跟字段、
#      跟换行、或直接在行尾都能识别；FLT=10 不会误判。为了可读性，仍然强制写在第一位。
#
# 【键名规则（扁平类 vs 树类）】
#   元键（两类都保留 {} 和 $X）：
#       {CLS}$X  {SUP}$X  {MIX}$X  {OBJMIX}$X  {FLT}$X
#   用户字段：
#       扁平类（FLT=1）：{hp}$X → hp        self[hp] / obj[hp]
#       树类  （FLT=0）：保持 {hp}$X 原样    self["{hp}$X"]
#   扁平类剥离后不再有 x 树内部节点（1.c.* / next 等），也不能再用
#   x_get/x_set 一类的树接口访问它。
# 
# 再增加一个语义，树的父亲可以是扁平。但是扁平的父亲不可以是树。所以Base就是扁
# 平对象。儿子的能力一定比父亲强而不能退化。但是一旦一条扁平继承链中的一个子类
# 进化成了树，那么它的父类也需要跟着一起升级，应该字段的规则都不一样的。所以一
# 般建议不要这么设计，如果扁平类确实需要一个树形的容器，更好的做法是在它的内部
# 直接组合一个树容器对象。而不是让自己升变。升变造成的
# 影响和后果是无法估量的，因为你不知道是否有人在类以外直接访问了类的字段，排查
# 起来非常麻烦。
# 
# 语义闭环。可以这么理解。扁平可以升级树。但是树只要是树就不能退化成扁平。就是
# 这个意思。只是升级很麻烦，但是Base和BaseX特殊，因为Base只有大写的元键，所以
# BaseX继承它的时候没有任何干扰，
# Base的字段不需要进行任何的剥离。这是唯一的特殊。
# 
# Base的打印函数就是打印关联数组。子类如果是x_tree需要自己实现打印函数。
# 
# 所以后期如果扁平类想升级成x_tree类。除了改实现中和使用代码中的键名和分隔符方
# 式。还要把模板中的根类指向BaseX，而不再是Base了。
# 
# 扁平类的固定字段仍建议都在模板中声明，可定位可追溯；业务上也可以用自定义分隔符
# 的动态键模拟一层浅嵌套。含动态键的类风险更高：框架不做键格式、值类型、生命周期
# 和索引校验，正确性只能由用户保证。动态键和索引列表由业务代码自行维护，不能当树字段使用。
# 
# 模板定义的时候扁平类和树类完全相同。最大不同是FLT字段的值一个是1一个是0。其他
# 字段规则完全相同。是否剥离大括号和$X发生在类对象生成的时候。
# 
# 继承描述的是「它本身是一种什么东西」；组合描述的是「它拥有一个附属部件」。这两
# 个本来就不是一回事。
# 
# 组合对象的Mixin链不自动传播，这一直是我们的设计原则，如果用户要调用组合对象的
# Mixin，那么他直接显式调用就行。


# ==============================================================================
# 【Mixin 使用说明】
#
# 当前版本支持 Mixin「方法注入」：
#   - {MIX} 字段：空格分隔的 Mixin 名列表，如 {MIX} => M_Swimmer M_Flyer
#   - 只注入方法，不注入字段（字段注入是明确不做的设计决定，见下文）
#   - 不做 {REQUIRES} 校验（当前仅作文档）
#
# 自动注入的优先级（由 xo_init 的注入顺序保证）：
#   类自身方法（含手写转发） > Mixin 方法 > 继承透传方法
# 即：子类自己定义的 > Mixin 注入的 > 从父类透传下来的。
#
# ------------------------------------------------------------------------------
# 【Mixin 当前实现状态】
#
#   已实现：
#     - Mixin 方法注入：xo_init 时从全局函数空间收集 M_Mixin名_* 方法，注入到类
#     - 优先级：类自身（含手写转发） > Mixin 注入 > 继承透传
#     - 多 Mixin 按 {MIX} 列表顺序，前面的优先
#     - 对象级动态 Mixin：运行期按对象增删（见下文【对象级 Mixin】）
#
#   M_XxxStaticTemplate 当前的作用：
#     - 文档：声明 Mixin 名、{REQUIRES} 字段依赖
#     - xo_init 只读它做 FLT 校验，不解析、不建对象（模板比关联数组省内存）
#
# ------------------------------------------------------------------------------
# 【明确不做的三件事（deliberate non-goals，不是 TODO）】
#
#   下面三条是可预见的"增强"，**决定不做**。原因不是实现难，而是它们会把
#   "字段/依赖从哪来"变成运行期推导，排查成本远大于收益。
#
#   1) Mixin 字段注入（{FIELDS} + 优先级 类自身 > Mixin > 继承）—— 不做
#
#      一旦允许 Mixin 往对象里补字段，一个对象的最终字段集就是
#      「类模板 + 若干 Mixin 模板 + 继承链」按优先级合并的结果。查一个字段时，
#      你无法只读一个模板就回答"它有没有、默认值是多少、谁覆盖了谁"，必须重建
#      整个合并过程；更糟的是"我明明写了默认值却没生效"——因为类模板里也声明了
#      同名字段，静默覆盖。
#
#      现在的规则只有一条，且是可 grep 的：
#        字段集 = 类模板声明的那一份；运行期不新增字段。
#      所以对象 Mixin 只注入方法。能力需要状态时，由类模板先声明字段
#      （例：BossBase 声明 {bi_cd}/{ms_cd}/{heal_cd} 给 INV/MIS/HEAL 用）。
#      这条耦合是**故意的**：它让"这个能力要哪些状态"出现在模板里、出现在 review 里。
#
#      将来真有"某个能力需要一堆状态"的情况，更好的替代是——在已声明的容器字段
#      下开命名空间，一个字段解决：{_state}$X{M_xxx}$X{count}$X 之类
#      （见上文临时属性约定）。
#      不需要框架去合并模板。
#
#   2) {REQUIRES} 运行期依赖校验 —— 不做
#
#      Mixin 读的字段由使用方保证（契约）。在 xo_init / 每次 add 时校验，等于把
#      一个静态可查的问题搬到运行期，还给热路径加检查；而且对象级 Mixin 的
#      add 在 tick 内发生，出错时机的语义更难界定。
#
#      更好的位置是测试期：写一个用例断言"每个使用 Mixin 的类都声明了它的
#      {REQUIRES} 字段"。零运行期成本，失败信息还带类名与字段名。
#      在没写这个用例之前，{REQUIRES} 就是文档，这是可接受的。
#
#   3) xo_obj_call_all 回落类方法 —— 不做（语义选择，不是缺口）
#
#      它是钩子扇出：每个持有者各跑一次；"没实现"的含义是"这个能力没有这类状态"，
#      不是"请用默认行为"。加回落会逼类侧留着空实现（那种空壳我们删过两次），
#      还会在钩子名与能力名撞车时把无关类方法当成默认钩子跑起来。
#      需要类侧参与时，显式在调用点写：类级逻辑 + xo_obj_call_all，顺序可见。
#
#   判据（以后想加增强时先过这一条）：
#      如果引入后，"某字段/某方法的实际来源"不能再靠**读一个地方**回答，
#      就不加。可推导性优先于少写几行声明。
#
# ------------------------------------------------------------------------------
# 【推荐做法：优先手写转发，需要时再用 Mixin 自动注入】
#
# 两种方式并存，手写转发优先级最高（它就是「类自身方法」）：
#
# 1) 手写转发（推荐用于「少数类共享」）：
#
#      common_restart() {
#          local -n self=$1
#          local dev=${self[{device_id}$X]}
#          do_reset "$dev"
#      }
#
#      Device_restart() { common_restart "$@" ; }    # 手写转发
#
# 2) Mixin 自动注入（推荐用于「多个不相关类共享」）：
#
#      M_RestartableStaticTemplate='
#          M_RestartableObj ->
#              {CLS} => M_Restartable
#              {MIX} =>
#      '
#
#      M_Restartable_restart() {
#          local -n self=$1
#          local dev=${self[device_id]}
#          do_reset "$dev"
#      }
#
#      # 类定义里声明 {MIX}
#      declare -gA DeviceObj=(
#          [{CLS}$X]=Device
#          [{SUP}$X]=Base
#          [{MIX}$X]='M_Restartable'
#      )
#
# 优先级：手写转发 > Mixin 注入 > 继承透传。同一方法名，手写转发优先。
# 迁移到 Mixin 时，先删掉手写转发，再在 {MIX} 里声明 Mixin 名。
#
# ------------------------------------------------------------------------------
# 【手写转发的 5 个优势（为什么仍推荐优先用它）】
#
#   - bash 函数天然全局可调用，手写转发只需一行，Mixin 省不了多少
#   - 手写转发显式可见，Mixin 自动注入是 xo_init 时 eval 生成，代码里搜不到
#   - 手写转发 set -x 一眼看到调用链，Mixin 需要理解优先级规则才能调试
#   - 手写转发是局部修改，Mixin 是全局重算（改一个 Mixin 影响所有使用方）
#   - 手写转发无「注入时机」概念，Mixin 要考虑 xo_init 前/后、字段/方法
#
# 判据：手写转发总数 < 30 行时，手写更划算；超过 30 行或需要声明式
#       能力查询时，再迁移到 Mixin。
#
# ------------------------------------------------------------------------------
# 【子类使用 Mixin 公共函数的规范】
#
#   - Mixin 公共方法命名：M_Mixin名_方法名（单下划线），注入到类
#   - Mixin 私有方法命名：M_Mixin名__方法名（双下划线），不注入
#   - 多 Mixin 同名方法：{MIX} 列表前面的优先（后处理时 declare -F 跳过已有）
#   - Mixin 内部只依赖 self 的字段，字段由使用方保证（契约）：
#       使用方类模板必须提供 Mixin 读取的字段，如 {device_id}
#   - Mixin 不要依赖「自己属于哪个类」，它是纯粹的「行为实现」
#   - Mixin 不要改 self 的元数据字段（{CLS}/{SUP}/{MIX}）
#
#   手写转发（common_* 函数）的临时状态：
#       - 默认不往 self 写临时属性，用局部变量 + REPLY 返回值
#       - 若确需跨调用保持状态，用「类别 + 子键」的两级命名空间
#         （下文的 {_x}{...} 都是这种简写；物理键形如 {_common_restart}$X{call_cnt}$X）：
#           如 {_common_restart}{call_cnt}
#       - 类字段禁止 common_ 开头（避免跟公共函数临时状态撞车）：
#           · 临时属性根 key 不能用 {_common_xxx}{...}
#           · 公共属性不能用 {common_xxx}
#           · 私有属性天然不冲突（{_大驼峰_字段}，common 是小写）
#       - 类的临时属性推荐语义化小写类别：
#           {_cache}{...}  {_tmp}{...}  {_state}{...}  {_retry}{...}
#
# ------------------------------------------------------------------------------
# 【Mixin 需要自己维护状态时怎么办】
#
#   不要指望字段注入（见上文【明确不做的三件事】）。按优先级两种做法：
#
#   1) 使用方类模板先声明标量字段（推荐，也是唯一适合每 tick 写的做法）：
#        BossBase 为 INV/MIS/HEAL 声明 {bi_cd}/{ms_cd}/{heal_cd} 就是这种。
#      Mixin 在方法里直接读写，前提是使用方保证（契约，{REQUIRES} 里写明）。
#
#   2) 状态确实很多时，可在**模板里用缩进声明的容器字段**下开命名空间：
#        模板：   {_state}          （中间容器不写箭头）
#                     {M_Cache}
#                         {count} => 0
#        运行期：只往里写叶子，走 x_insert_token_dict / x_insert_dict / x_qinserts
#
#      两个硬约束：
#        - 容器必须在模板里声明（空容器模板表达不了，见下文【值的类型标记】）。
#          运行期绝不能手写 self[$k]='{}'：会绕过 x 的节点与索引维护
#          （.c / .s / next / .t），结构直接坏掉，x_walk / x_dump 读出来是错的。
#        - 运行期"造新节点"等于字段集偏离模板（字段注入的变体），只适合低频状态；
#          每 tick 都要写的请用做法 1。
#
#      现状：本仓库没有任何运行期造节点的调用点（grep 可证）。需要状态时先问
#      "能不能在模板里加一个字段"——通常可以，而且更便宜。
#
# ==============================================================================
#
# 命名空间约定：
#   - 用户类：大驼峰，如 Animal / NetworkCard
#   - Mixin：M_ 前缀 + 大驼峰，如 M_Swimmer / M_Flyer
#   - M_ 前缀是 Mixin 保留的命名空间，用户类不要用 M_ 开头
#
# 模板会自动生成类对象 BaseObj
#
# M_Swimmer_swim() { ... }

# 类名      ->  大驼峰
# 方法名    ->  小写蛇形
# Mixin类   ->  M_大驼峰
# Mixin方法 ->  小写蛇形
#
# 元类属性      {大写字段,如CLS等}  拷贝(除了定义该定义的值用户不要去乱设置值或者增删)
# 公共属性      {小写蛇形}          拷贝
# 私有属性      {_类名_小写字段}    拷贝（父类方法要用），类名大驼峰
#               Mixin 也用完整类名：M_Blink 的私有字段是 {_M_Blink_字段}
#               字段由使用方类模板声明；Mixin 只注入方法，不注入字段
# 公共方法      类名_方法名         透传生成
# 私有方法      类名__方法名        不生成（子类调不到）
#               Mixin 私有方法 M_Blink__方法 同样不注入
# 临时属性      {_小写类别}{...}    不继承（运行时对象的动态数据，真子容器）
# Mixin 方法    M_Mixin名_方法名    注入时生成

# 【值的类型标记：哨兵值】
#   x 用「内容 + 分隔符 $X」表示特殊值（定义在 x.in 顶部）：
#     X_VALUE_NULL     = "null$X"    显式 null（有键、值为空）
#     X_VALUE_NULL_OBJ = "{}$X"      空字典
#     X_VALUE_NULL_ARR = "[]$X"      空数组（另有 TRUE / FALSE）
#
#   $X 就是键路径里那个分隔符，默认 $'\034'（0x1C），**可自定义**：担心数据里
#   出现 0x1C 时，把 X 换成更长的序列即可（x.in 顶部已留了 $'\034\035\036\037'
#   的写法），其余代码不用改。
#   分隔符是值的一部分：没有它的 "null" / "{}" 只是普通字符串。x_insert* 靠这个
#   后缀写 .t 类型位，x_type_of / x_dump 靠它还原语义；xo 的类继承树就是用
#   X_VALUE_NULL 插入节点、再由 x_insert 在有子类时自动升变容器。
#
#   我们只关心两个：NULL 与 空字典。**解析器支持把它们写进模板**，但本项目约定
#   不这么写——理由是写法别扭、易错，不是能力缺失（实测）：
#
#     {f} => ${X_VALUE_NULL_OBJ}   正确建出空字典（节点 .t = X_TYPE_OBJ，无叶子值）
#     {f} => ${X_VALUE_NULL}       正确建出 null 叶子
#     {f} => {}                    串 "{}"：缺分隔符 → 普通标量，不是空字典
#
#   为什么不写：
#     - 模板是单引号字符串，插哨兵变量得断开引号拼接；换成 heredoc 又会把缩进与
#       反斜杠转义搞乱（模板对缩进敏感），比直接写字段难维护得多；
#     - 漏掉分隔符不会有任何报错，只会静默退化成普通字符串——最难查的一类错；
#     - 真需要空容器 / null 时，运行期 x_insert* 直接传哨兵变量，意图更清楚。
#
#   附：解析顺序是「先定键、再看值」——
#     · 键：从 `{` 开始扫，`\` 会连同下一个字符一起跳过，所以 `\}` 不会闭合，
#       遇到**未转义**的 `}` 才闭合；键文本随后做一次 str_unescape；
#     · 值：闭合之后到行尾的剩余部分里找 `=>`，取 `=> ` 之后的内容，同样
#       str_unescape 一次。
#   因此值以 `{` 开头**不会**被误判成键（键的扫描早已结束）。两者的差别在
#   「键要处理转义括号、值不需要」，反转义本身是同一套 str_unescape。
#   键里要带右括号必须写 `\}`（值里不用，也不需要）。但这种键名极难维护，
#   不建议这么干——命名里用下划线/字母数字，别用花括号。
#
# 【模板的边界：只能表达静态结构】
#   模板是字面量字符串：值不展开变量，键不能动态生成。
#
#   结构标记只有一条规则：**只有字典叶子写 `=>`**，其余（含中间容器）都不写箭头；
#   `->` 只出现在首行的对象名上，纯装饰（解析器只检测 `=>`）。
#
#       FooObj ->                     ← 首行：对象名 + ->
#           {_state}                  ← 中间容器：只有键名，不写箭头
#               {M_Cache}
#                   {count} => 0      ← 叶子：=> 后面是值
#       # 叶子物理键 = {_state}$X{M_Cache}$X{count}$X
#
#   常见错法（都实测过）：
#       {k} =>           容器，但解析器报 "'=> ' without trailing space"（噪声）
#       {k} =>  (带空格)  变成叶子（值为空），嵌套直接失效
#       {k} ->           能解析成容器（解析器只认 `=>`），但不是约定写法，别用
#
#   带变量的内容（运行期算出的键或值）只能在运行期写，且必须走 x 的插入 API，
#   不能直接给关联数组赋值（会绕过 .c/.s/next/.t 维护）。
#   所以容器字段的现实用法是：模板声明固定骨架，内容运行期填；
#   每 tick 都要写的状态一律用标量字段。
#
# 标量 = 类型固定的值
#   子类不能改类型。改类型 x_insert 报错。
#
# 注意：Base 的 {SUP} 为空表示「无父类」，与 NULL=扩展点 语义无关，
# Base 是唯一特例。

# ---------------- 框架全局变量 ----------------------------------------------

# 继承树（x_tree 对象）：每个非根节点的 physical_full_key 路径即继承链
# tree -> 
#     Base (容器)
#     └── A (容器)
#         ├── B (容器)
#         │   └── C (叶子)
#         └── D (叶子)
# 每个类插入时值统一写 X_VALUE_NULL，有子类的节点由 x_insert 自动升变成容器
declare -gA XO_CLASS_INHER_TREE=()
declare -gA XO_METHOD_INHERITED=()

# 扁平类保留的元键（其余字段一律剥成扁平键）。和 _xo_field_key 的判定保持一致。
declare -gA XO_FLAT_META=(
    ["{CLS}$X"]=1
    ["{SUP}$X"]=1
    ["{MIX}$X"]=1
    ["{OBJMIX}$X"]=1
    ["{FLT}$X"]=1
)
declare -g XO_INIT_PROGRESS=${XO_INIT_PROGRESS:-0}
declare -g XO_INIT_PROGRESS_FD=${XO_INIT_PROGRESS_FD:-2}
declare -gi XO_INIT_TOTAL=0
declare -gi XO_INIT_DONE=0
# 整行布局：loading classes  19/27  [###############       ]  72%
declare -gi XO_PROGRESS_BAR_MAX=24

declare -gA XO_OBJ_POOL=()
# 预留 OBJ_1 ~ OBJ_10 给系统特殊对象（如全局单例、框架内部对象），
# 用户对象从 OBJ_11 开始。修改此值时同步更新预留范围。
declare -gi XO_OBJ_SEQ=10

# -------------------资源回收-----------------------
declare -gA XO_RES_COUNT=() XO_RES_MARKET=() XO_RES_LIMIT=()
# 回收市场默认容量
declare -gi XO_RES_LIMIT_DEFAULT=512

# xo_save / xo_load 的快照格式版本与默认目录。
# 格式版本和库版本分开：库升级不一定要改快照格式。
readonly XO_SAVE_FORMAT_VERSION='2'
XO_SAVE_DEFAULT_DIR='./xo_save'
# XO_RESET_FIELDS: 类声明的裸字段名
# XO_RESET_DEF["$cls|$key"]: 物理 key 的默认值
# XO_RESET_DEF["|$cls"]:     物理 key 列表（prepare 时算一次）
#                            如果没有就是空，同时作为已经 prepare 的标志
#                            (判断键不是判断值)
# 类文件也会重复 declare -gA XO_RESET_FIELDS；不带 =() 的声明不会清空已有 key，
# 这样无论 xo.sh 和类文件谁先 source，写入都不会退化成索引数组。
declare -gA XO_RESET_FIELDS XO_RESET_DEF=()

# 分派表：
#           记录对象方法的最终映射
#           "OBJ_x|method" => "M_Mixin_method"
#           记录同名方法的所有观察者，按加入顺序
#           "OBJ_x||method" => "M_A_method M_B_method"
#           记录对象持有的 Mixin 方法
#           "OBJ_x"         => method_1 method_2
declare -gA XO_OBJ_METHOD=()
# 当前持有动态能力的对象集合；xo_obj_bury/fire 靠它做「是否需要清理路由」的廉价门控。
# 纯钩子型 Mixin 没有公共方法，不能靠 XO_OBJ_METHOD[$obj] 判断。
declare -gA XO_OBJ_MIXED=()

# -------------------初始化管理---------------------
# 类方法管理资源池，只声明不能初始化，因为各个类都会追加
declare -gA XO_CLASS_METHODS
# Mixin 方法资源池
declare -gA XO_MIXIN_METHODS
# 类模板(树类)和类对象(扁平类)资源池
# 注意：<cls>Obj / <cls>StaticTemplate / <cls>ObjStr 仍按每类全局变量保存，
# 不收进大表。原因：
#   1. <cls>Obj 是真正的关联数组，Bash 没有嵌套数组；压平成 "cls|key"
#      或序列化成字符串，会毁掉 local -n 和 born/fire 的热路径。
#   2. _xo_check_statement_match 的反向校验依赖 compgen 扫描全局变量名
#      （*Obj / *StaticTemplate），再和这里的注册表比对。收进大表后扫描
#      不到这些名字，漏注册/多余注册就无法发现。
#   3. <cls>ObjStr 虽可收编，但 born 每次要多一次 hash 查找，且会割裂
#      Obj/ObjStr 的命名对应关系，收益不抵成本。
declare -gA XO_CLASS_TREE_TMPL_VARS
declare -gA XO_CLASS_FLAT_OBJ_VARS



# ---------------- 根类区域 --------------------------------------------------
# 模板规范：
#   {字段} => 值
#     - "=> " 后的第一个空格是语法部分，不属于值
#     - 值后面不要有尾随空格，否则会被当作值的一部分
#     - 值前面不要加额外空格，否则会被当作值的一部分
#   此规则对 {CLS} / {SUP} / {MIX} 及所有用户字段统一生效。
#
#   例（正确）：{CLS} => Base        -> 值为 `Base`
#   例（正确）：{CLS} =>             -> "=> " 后无内容，值为空
#   例（错误）：{CLS} => Base[SP]    -> 尾随空格进值，CLS 变成 "Base "
#   例（错误）：{CLS} =>[SP][SP]Base -> 第二个空格进值，值为 " Base"

# 注册类方法
declare -gA XO_CLASS_METHODS XO_CLASS_FLAT_OBJ_VARS
XO_CLASS_METHODS[Base]='print print_meta born retire save_state load_state'
XO_CLASS_FLAT_OBJ_VARS[BaseObj]=1


declare -gA BaseObj=(
    # 类名（所有类的根，唯一允许 {SUP} 为空的类）
    [{CLS}$X]=Base
    # 父类名：Base 为空表示无父类，是唯一特例
    [{SUP}$X]=""
    # 类级 Mixin 列表（空格分隔，顺序即优先级）：类自身 > 靠前的 Mixin > 继承
    [{MIX}$X]=""
    # 是否是扁平类，默认Base是扁平类是一切类的跟
    # 由于它没有小写键，所以只剥离树中的工具键，外观看起来它是扁平类
    # 或者x_tree完全没有区别
    [{FLT}$X]=1
)

#-------------------------------------------------------------------------------

Base_print_meta () {
    local -n self=$1
    local indent=${2:-4}

    local pad key
    printf "%s ->\n" "$1"
    printf -v pad '%*s' "$indent" ''
    for key in "{CLS}$X" "{SUP}$X" "{FLT}$X" "{MIX}$X" ; do
        printf '%s%s => %s\n' "$pad" "${key@Q}" "${self[$key]@Q}"
    done
    key="{OBJMIX}$X"
    [[ -n "${self[$key]+_}" ]] &&
        printf '%s%s => %s\n' "$pad" "${key@Q}" "${self[$key]@Q}"
}

#-------------------------------------------------------------------------------

# 扁平对象的调试打印。
# 参数与 BaseX_print 一致：print <obj> [indent] [mask]
# 只使用 bit1（值）和 bit3（key 排序）；bit0/bit2 对扁平对象无意义，忽略。
# 默认 0b1010：打印值，并按 key 排序。
Base_print () {
    local -n self=$1
    local indent=${2:-4}
    local -i mask=${3:-$((2#1010))}
    local pad key
    local -a keys=("${!self[@]}")

    xo_call "$1" print_meta "$indent"

    printf -v pad '%*s' "$indent" ''
    (( mask & 8 )) && array_sort keys
    for key in "${keys[@]}" ; do
        [[ -n "${XO_FLAT_META[$key]+_}" ]] && continue
        if (( mask & 2 )) ; then
            printf "%s%s => %s\n" "$pad" "${key@Q}" "${self[$key]@Q}"
        else
            printf "%s%s\n" "$pad" "${key@Q}"
        fi
    done
}

#-------------------------------------------------------------------------------

Base_born ()
{
    # 默认构造后钩子，子类可覆盖：模板字段已写入、对象已进池之后调用
    # $1=对象句柄，$2..=用户构造参数
    :
}

#-------------------------------------------------------------------------------

Base_retire ()
{
    # 默认"退役"钩子（对应 born）：对象**离开世界**之前调用，子类可覆盖。
    # 两种离开方式共用它：bury（肉体也销毁）和 fire（肉体留着待返聘）。
    # 这里要理解成"埋葬对象的记忆与灵魂"，不是消灭它的肉体：
    # 帧上残留要擦掉、持有的其它对象要一并退役（例：Plane_retire 处理武器对象）。
    # 框架要求每个类都有 <CLS>_retire（继承 Base_retire 即可），缺失会被当成错误。
    # $1=对象句柄
    :
}

# 默认快照钩子：没有外部文件的类不需要覆盖。
Base_save_state () { : ; }
Base_load_state () { : ; }

# ----------------------------------------------------------------------------

declare -gA XO_CLASS_METHODS
XO_CLASS_METHODS[BaseX]='print'
declare -gA XO_CLASS_TREE_TMPL_VARS
XO_CLASS_TREE_TMPL_VARS[BaseXStaticTemplate]=1


# 所有的 x_tree 类的根，它本身是 Base 子类，Base是所有扁平类的根
readonly BaseXStaticTemplate='
    BaseXObj -> 
        # 类名（所有 x_tree 类的根）
        {CLS} => BaseX
        {SUP} => Base
        # 类级 Mixin 列表（空格分隔，顺序即优先级）：类自身 > 靠前的 Mixin > 继承
        {MIX} => 
        # 不是扁平类，是 x_tree
        {FLT} => 0
    '

#-------------------------------------------------------------------------------

# 树对象的调试打印。
# 参数与 Base_print 一致：print <obj> [indent] [mask]
# bit0/1/2/3 全部有效，直接透传给 x_dump。
# 默认 0b1010：打印值，并按对象 key 排序。
BaseX_print () {
    local indent=${2:-4}
    local -i mask=${3:-$((2#1010))}
    local -a r_BaseX_print__meta=(
        '{CLS}' '{SUP}' '{FLT}' '{MIX}' '{OBJMIX}'
    )
    x_dump "$1" '' "$indent" "$mask" r_BaseX_print__meta
}

#-------------------------------------------------------------------------------

_xo_init_get_class_inher_chain ()
{
    local var_name super cls
    local -A cls_super=() cls_has_child=()
    local re='^([ ]+)\{SUP\} => (.*)$'

    # ---- 1. 收集 类名 -> 父类名（排除 Mixin 和 Base 自身）----
    for var_name in "${!XO_CLASS_TREE_TMPL_VARS[@]}" ; do
        cls=${var_name%StaticTemplate}

        str_grep_first_line "${!var_name}" "$re" 2
        super=$REPLY

        # 契约：除 Base 外，所有类的 SUPER 非空
        if [[ -z "$super" ]] ; then
            die ERR "Class:$cls SUPER is NULL (only Base have empty SUPER)!"
            return 1
        fi

        cls_super[$cls]=$super
        cls_has_child[$super]=1
    done

    for var_name in "${!XO_CLASS_FLAT_OBJ_VARS[@]}" ; do
        local -n var_obj=$var_name
        cls=${var_obj["{CLS}$X"]}
        [[ "$cls" == 'Base' ]] && continue
        super=${var_obj["{SUP}$X"]}
        # 契约：除 Base 外，所有类的 SUPER 非空
        if [[ -z "$super" ]] ; then
            die ERR "Class:$cls SUPER is NULL (only Base have empty SUPER)!"
            return 1
        fi
        cls_super[$cls]=$super
        cls_has_child[$super]=1
    done

    # ---- 2. 初始化继承树 ----
    declare -gA XO_CLASS_INHER_TREE=()
    x_init XO_CLASS_INHER_TREE "$X_TYPE_OBJ"

    # ---- 3. 校验所有类的 SUPER 链 ----
    #   *. 遍历所有类，沿 SUPER 链向上
    #   *. 遇到 1 → 环
    #   *. 遇到缺失的 SUPER → 悬空引用
    #   *. 到达 Base 或已验证节点 → 整条路径标 2
    #   *. 校验完所有类后，再只给叶子类拼路径、插入 x_tree
    # 颜色标记：
    #   0/未设置 = 未访问
    #   1        = 当前路径上
    #   2        = 已验证无环
    #
    # 不能先按“有没有子类”跳过：纯环上的每个节点都有子类，
    # 先跳过会把整条环漏掉，永远不会触发环检测。
    local cur cls path
    local -a chain
    local -i _ci
    local -A _state=()

    for cls in "${!cls_super[@]}" ; do
        [[ "${_state[$cls]:-0}" == 2 ]] && continue
        chain=()
        cur=$cls
        while [[ "$cur" != 'Base' ]] ; do
            case "${_state[$cur]:-0}" in
                2) break ;;
                1) die ERR "Class:$cls SUPER chain circular"\
                        "at:$cur (path: ${chain[*]} -> $cur)"
                   return 1
                   ;;
            esac
            # 悬空引用：SUPER 指向一个未定义的类
            if [[ -z "${cls_super[$cur]+_}" ]] ; then
                die ERR "Class:$cls SUPER chain hits undefined"\
                        "class:$cur (path: ${chain[*]} -> $cur)"
                return 1
            fi
            _state[$cur]=1
            # 尾部追加；后面只用于错误路径，叶子路径会在下面重建。
            chain+=("$cur")
            cur=${cls_super[$cur]}
        done
        # 整条路径已验证；标黑，后续类命中它时不必再走。
        for cur in "${chain[@]}" ; do
            _state[$cur]=2
        done
    done

    # ---- 4. 只插入叶子完整路径 ----
    #
    # 叶子完整路径唯一，x_insert 会自动创建中间容器；
    # 所以不需要再查路径是否已存在，也不会往已有容器上写叶子值。
    for cls in "${!cls_super[@]}" ; do
        # 有子类的类是中间容器，x_insert 会从叶子路径自动创建。
        [[ -n "${cls_has_child[$cls]+_}" ]] && continue

        chain=()
        cur=$cls
        while [[ "$cur" != 'Base' ]] ; do
            chain+=("$cur")
            cur=${cls_super[$cur]}
        done

        # chain 是 leaf→...→A，反向拼成 {Base}$X{A}$X...$X{leaf}$X。
        path="{Base}$X"
        for (( _ci=${#chain[@]}-1 ; _ci>=0 ; _ci-- )) ; do
            path+="{"${chain[_ci]}"}$X"
        done

        # 路径完全由已校验的类名拼成，且只插叶子，使用轻校验的 x_insert_dict。
        x_insert_dict XO_CLASS_INHER_TREE "$path" "$X_VALUE_NULL" || {
            die ERR "Class:$cls failed to insert into XO_CLASS_INHER_TREE"\
                    "(path:$path)"
            return 1
        }
    done

    return 0
}

#-------------------------------------------------------------------------------

_xo_check_mixin_to_class_match ()
{
    local cls=$1 mixin=$2 flat
    local -n cls_obj="${cls}Obj"
    local -n mixin_tmpl="${mixin}StaticTemplate"
    flat=${cls_obj[{FLT}$X]}
    # 约定：FLT 必须是 {REQUIRES} 的第一个 token（见文件头的"Mixin 扁平声明约定"）。
    # 用 regex 匹配 token 边界：FLT 写在行尾、后面跟换行/空格都能识别；FLT=10
    # 不会误判。
    if ((flat==1)) &&
        [[ "$mixin_tmpl" =~ (^|[[:space:]])FLT=0([[:space:]]|$) ]] ; then
        die ERR "Cls:${cls} FLT=1 but mixin:${mixin} FLT=0"
        return 1
    elif ((flat==0)) &&
        [[ "$mixin_tmpl" =~ (^|[[:space:]])FLT=1([[:space:]]|$) ]] ; then
        die ERR "Cls:${cls} FLT=0 but mixin:${mixin} FLT=1"
        return 1
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 根据所有的类模板变量动态生成所有类的类对象，并且动态更新类实例函数。
# 当前 x_walk 的顺序本来就能保证是 拓扑序（父先于子），但是不是 DFS 前序
# 所以按照 x_walk 的顺序直接覆盖就行。
#
# 扁平类（FLT=1）在构建时就写成扁平关联数组：不建 x 树、不插节点，
# 只在最后序列化一次 ObjStr。树类（FLT=0）仍走原来的"拷贝父类树 + x_insert"路径。
#
# ---- 初始化进度（可选，默认关闭） ----
# 调用方在 xo_init 之前设置 XO_INIT_PROGRESS=1 打开，输出走文件描述符
# XO_INIT_PROGRESS_FD（默认 2=stderr）。游戏里用 fd 1（stdout）并在备用屏幕内显示，
# 退出时随备用屏幕一起消失。默认关闭，所以测试/管道输出不会被打扰。
#
_xo_progress_count ()
{
    XO_INIT_TOTAL=$((
        ${#XO_CLASS_TREE_TMPL_VARS[@]} + ${#XO_CLASS_FLAT_OBJ_VARS[@]}
    ))
}

#-------------------------------------------------------------------------------

_xo_progress_draw ()
{
    (( XO_INIT_PROGRESS )) || return 0
    local -i pct=0 bars=0 width=${COLUMNS:-80} barw=0 linelen=0 padv=0
    (( XO_INIT_TOTAL > 0 )) && pct=$(( XO_INIT_DONE * 100 / XO_INIT_TOTAL ))
    # 终端宽度自适应：整行不超过 COLUMNS-2；窄终端缩条，宽终端最多 24 格
    barw=$(( width - 33 ))
    (( barw < 8 )) && barw=8
    (( barw > XO_PROGRESS_BAR_MAX )) && barw=$XO_PROGRESS_BAR_MAX
    bars=$(( pct * barw / 100 ))
    local bar='' pad=''
    (( bars > 0 )) && printf -v bar '%*s' "$bars" ''
    bar=${bar// /#}
    printf -v bar '%-*s' "$barw" "$bar"
    # 居中：用最大行宽算一次，保证每次 \r 重画位置不变
    linelen=$(( 31 + barw ))
    (( width > linelen )) && padv=$(( (width - linelen) / 2 ))
    (( padv > 0 )) && printf -v pad '%*s' "$padv" ''
    printf '\r%sloading classes %3d/%d  [%s] %3d%% ' \
        "$pad" "$XO_INIT_DONE" "$XO_INIT_TOTAL" \
        "$bar" "$pct" >&"$XO_INIT_PROGRESS_FD"
}

#-------------------------------------------------------------------------------

_xo_progress_finish ()
{
    (( XO_INIT_PROGRESS )) || return 0
    _xo_progress_draw
    printf '\n' >&"$XO_INIT_PROGRESS_FD"
}

#-------------------------------------------------------------------------------

_xo_init_class ()
{
    _xo_init_class_cb ()
    {
        # leaf / leaf_null / obj / obj_empty / arr / arr_empty
        local token=$5 full_key=$6 k
        local cls=${token:1:-1} father=${full_key%"$X$token$X"}
        father=${father##*"$X"}
        father=${father:1:-1}

        # 获取当前类对象。扁平类只有一种定义方式：直接数组 <Cls>Obj（元键带 $X）。
        # 模板 *StaticTemplate 只允许树类使用。
        local tmpl_var="${cls}StaticTemplate"
        local _tmpl_src=${!tmpl_var}
        local -i _direct=0 node_type
        # 本类显式声明的 FLT（没有就继承父类）
        local _own_flt='' _has_flt=''

        if [[ -n "$_tmpl_src" ]] ; then
            local -A temp_obj=()
            x_rebuild_from_dump temp_obj "$_tmpl_src" || {
                die ERR "Class Template:${cls}StaticTemplate is invalid!"
                return 1
            }
            _own_flt=${temp_obj[{FLT}$X]:-}
            [[ -n "${temp_obj[{FLT}$X]+_}" ]] && _has_flt=1
        else
            # 直接数组：不拷贝到 temp_obj，合并时直接展开 cur_obj。
            # declare 的实参先展开、再赋值，所以 "父类 + 本类" 同一次 declare 里
            # 读到的是覆盖前的本类对象，安全。
            local -n cur_obj=${cls}Obj
            _direct=1
            _own_flt=${cur_obj[{FLT}$X]:-}
            [[ -n "${cur_obj[{FLT}$X]+_}" ]] && _has_flt=1
        fi

        # 扁平属性：显式声明的 FLT 优先，否则继承父类（Base 是根，声明了 FLT=1）。
        # 扁平类的父类一定是扁平类；树类的父类可以是树类，也可以是 Base（BaseX 场景）。
        local flat=1
        local -i is_flat_father=0
        if [[ "$cls" != 'Base' ]] ; then
            local -n father_obj0=${father}Obj
            is_flat_father=${father_obj0[{FLT}$X]:-0}
            if [[ -n "$_has_flt" ]] ; then
                flat=$_own_flt
            else
                flat=$is_flat_father
            fi
        fi

        # 定义方式与类类型必须一一对应：
        #   扁平类 -> 直接数组（唯一写法）；树类 -> StaticTemplate（唯一写法）。
        if (( flat )) && (( ! _direct )) ; then
            die ERR "Cls:${cls} is flat: define ${cls}Obj, StaticTemplate"\
                    "is tree-class only"
            return 1
        fi
        if (( ! flat )) && (( _direct )) ; then
            die ERR "Cls:${cls} is a tree class: use ${cls}StaticTemplate,"\
                    "not ${cls}Obj"
            return 1
        fi

        if (( flat )) ; then
            # ---- 扁平类：不建 x 树；父类(扁平)KV 直接拷贝，本类字段按扁平键写入 ----
            # 直接数组的键已经和实例一致（元键 {X}$X、用户字段裸键），不需要剥离。
            #
            # 一次 declare 完成"父类 KV + 本类 KV"：@K 展开成 key value 配对（每对
            # 相邻，内部顺序是哈希序），两段展开按文本先后拼进同一个词链表；declare
            # 按词序逐对 assoc_insert，同键后写覆盖先写 —— 所以本类字段一定覆盖父类
            # 同名字段。同时省掉"先拷到 temp_obj"的一步（~300µs/类）。
            if ((BASH_GRAMMAR[at_K_var_substitution])) ; then
                if [[ "$cls" == 'Base' ]] ; then
                    # 低版本的 bash 上必须用 eval 保护起来，不然会报语法错误
                    eval -- 'declare -gA "BaseObj=(${cur_obj[*]@K})"'
                else
                    eval -- 'declare -gA "${cls}Obj=(${father_obj0[*]@K} ${cur_obj[*]@K})"'
                fi
            else
                # 4.x 没有 @K：先把本类字段存进 temp_obj，再覆盖成父类，最后合并回来。
                local -A temp_obj=()
                local _k
                for _k in "${!cur_obj[@]}" ; do
                    temp_obj[$_k]=${cur_obj[$_k]}
                done
                if [[ "$cls" == 'Base' ]] ; then
                    declare -gA "BaseObj=()"
                    local -n _flat_obj="BaseObj"
                else
                    declare -gA "${cls}Obj=()"
                    local -n _father_obj="${father}Obj"
                    local -n _flat_obj="${cls}Obj"
                    for _k in "${!_father_obj[@]}" ; do
                        _flat_obj[$_k]=${_father_obj[$_k]}
                    done
                fi
                for _k in "${!temp_obj[@]}" ; do
                    _flat_obj[$_k]=${temp_obj[$_k]}
                done
            fi
            # Base 是根：没有父类，也不需要更新/透传实例方法
        elif (( is_flat_father )) ; then
            # ---- 树类，但父类是扁平类（当前只有 Base -> BaseX 这一种） ----
            # 扁平父类不能有用户字段：树类没法从扁平键继承字段，混着建会得到混合键。
            # Base 只有元键，所以 BaseX 合法；其它情况直接报错，不允许"扁平升变为树"。
            for k in "${!father_obj0[@]}" ; do
                [[ -n "${XO_FLAT_META[$k]+_}" ]] || {
                    die ERR "Cls:${cls}: 树类的父类 ${father}"\
                            "是扁平类且含用户字段 '${k}'（禁止扁平升变为树）"
                    return 1
                }
            done
            # 父类只有元键，自己的模板里已经包含这些元键，直接从模板建树。
            if ((BASH_GRAMMAR[at_K_var_substitution])) ; then
                # 低版本 bash 的语法保护
                eval -- 'declare -gA "${cls}Obj=(${temp_obj[*]@K})"'
            else
                declare -gA "${cls}Obj=()"
                local -n _flat_obj="${cls}Obj"
                local _k
                for _k in "${!temp_obj[@]}" ; do
                    _flat_obj[$_k]=${temp_obj[$_k]}
                done
            fi
        else
            # 树类 + 树父类：复制父类树，再把当前类的叶子 x_insert 上去
            if ((BASH_GRAMMAR[at_K_var_substitution])) ; then
                eval -- 'declare -gA "${cls}Obj=(${father_obj0[*]@K})"'
            else
                declare -gA "${cls}Obj=()"
                local -n _father_obj="${father}Obj"
                local -n _flat_obj="${cls}Obj"
                local _k
                for _k in "${!_father_obj[@]}" ; do
                    _flat_obj[$_k]=${_father_obj[$_k]}
                done
            fi

            _xo_init_class_cb_insert_cb ()
            {
                local type=$1 value=$4 index_key=$3 expected sentinel
                case "$type" in
                    "$X_NODE_KIND_LEAF"|"$X_NODE_KIND_LEAF_NULL")
                        x_insert "${cls}Obj" "$index_key" "$value"
                        return $? ;;
                    "$X_NODE_KIND_OBJ"|"$X_NODE_KIND_ARR")
                        # 非空容器不显式写：子节点会自动建/合并；类型冲突由子
                        # 节点报错。
                        return 0 ;;
                    "$X_NODE_KIND_OBJ_EMPTY")
                        expected=$X_NODE_KIND_OBJ sentinel=$X_VALUE_NULL_OBJ ;;
                    "$X_NODE_KIND_ARR_EMPTY")
                        expected=$X_NODE_KIND_ARR sentinel=$X_VALUE_NULL_ARR ;;
                    *)
                        die ERR "class:$cls father:$father key:$index_key has"\
                                "bad template node kind:$type."
                        return 1 ;;
                esac

                # 空容器必须查父类现状：x_insert 遇到普通标量会静默覆盖，不能交
                # 给它兜底。
                # 普通叶子，叶子层覆盖，null还有穿透的特权
                # 状态机如下：
                #     父类已有节点      当前要写空对象  当前要写空数组
                #     不存在 UNKNOWN    写入            写入
                #     LEAF_NULL         升变写入        升变写入
                #     普通标量 LEAF     报错            报错
                #     非空对象 OBJ      报错            报错
                #     空对象 OBJ_EMPTY  跳过            报错
                #     非空数组 ARR      报错            报错
                #     空数组 ARR_EMPTY  报错            跳过
                x_get_node_type "${cls}Obj" "$index_key" 'path'
                node_type=$?
                case "$node_type" in
                    "$X_NODE_KIND_UNKNOWN"|"$X_NODE_KIND_LEAF_NULL")
                        x_insert "${cls}Obj" "$index_key" "$sentinel" ;;
                    "$X_NODE_KIND_LEAF")
                        die ERR "class:$cls father:$father key:$index_key is"\
                                "a normal leaf."
                        return 1 ;;
                    "$X_NODE_KIND_OBJ"|"$X_NODE_KIND_OBJ_EMPTY")
                        if [[ "$expected" != "$X_NODE_KIND_OBJ" ]] ; then
                            die ERR "class:$cls father:$father key:$index_key"\
                                    "is a dict."
                            return 1
                        fi
                        if [[ "$node_type" == "$X_NODE_KIND_OBJ" ]] ; then
                            die ERR "class:$cls father:$father key:$index_key"\
                                    "is not an empty dict."
                            return 1
                        fi
                        return 0 ;;
                    "$X_NODE_KIND_ARR"|"$X_NODE_KIND_ARR_EMPTY")
                        if [[ "$expected" != "$X_NODE_KIND_ARR" ]] ; then
                            die ERR "class:$cls father:$father key:$index_key"\
                                    "is an array."
                            return 1
                        fi
                        if [[ "$node_type" == "$X_NODE_KIND_ARR" ]] ; then
                            die ERR "class:$cls father:$father key:$index_key"\
                                    "is not an empty array."
                            return 1
                        fi
                        return 0 ;;
                    *)
                        die ERR "class:$cls father:$father key:$index_key has"\
                                "bad existing node type:$node_type."
                        return 1 ;;
                esac
            }

            x_walk temp_obj '' _xo_init_class_cb_insert_cb || {
                die ERR "Class:${cls} cover father:${father} fail!"
                return 1
            }
        fi

        if [[ "$cls" != 'Base' ]] ; then
            # ---- Mixin 方法注入（在继承透传之前，保证 Mixin 优先于继承） ----
            # 优先级：类自身方法 > Mixin 方法 > 继承透传方法
            # Mixin 公共方法命名：M_Mixin名_方法名（单下划线）
            # Mixin 私有方法命名：M_Mixin名__方法名（双下划线），不注入
            # 多 Mixin 同名方法：{MIX} 列表前面的优先（后处理时 declare -F 跳过已有）
            local -n mix_self="${cls}Obj"
            local mix_list=${mix_self["{MIX}$X"]}

            if [[ -n "$mix_list" ]] ; then
                local mix mix_pattern mix_fn mm
                for mix in $mix_list ; do
                    # 校验混入的Mixin和当前类的扁平属性是否匹配
                    _xo_check_mixin_to_class_match "$cls" "$mix" || return $?

                    # 这里是轮询列表所以千万不能加双引号
                    for mm in ${XO_MIXIN_METHODS[$mix]} ; do
                        mix_fn="${cls}_${mm}"
                        # 类自身已有 → 保留（类自身优先）
                        # 前面的 Mixin 已注入 → 保留（列表前面的优先）
                        declare -F "$mix_fn" >/dev/null && continue
                        eval -- "${mix_fn} () { ${mix}_${mm} \"\$@\" ; }"
                        XO_METHOD_INHERITED[$mix_fn]=$mix

                        # 当前类新增加的方法要更新类方法管理资源池
                        XO_CLASS_METHODS[$cls]+=${XO_CLASS_METHODS[$cls]:+ }$mm
                    done
                done
            fi

            # ---- 路径压缩：直接把子类方法指向「最终实现类」----
            #
            # 目的：避免深继承链层层转发。若 Base→A→B→C，不压缩时 C_speak 会变成
            #       C_speak() { B_speak "$@" ; }，调用时 B→A→Base 三层栈开销。
            #       压缩后 C_speak() { Base_speak "$@" ; }，一次直达。
            #
            # 为什么「只查一次表」就够？（这段最容易让后来人误判成 bug）
            #
            #   关键前提：_xo_init_class 由 x_walk 驱动，x_walk 是拓扑序遍历，
            #            父类一定先于子类处理。所以当处理当前类 cls 时，父类 father
            #            的方法生成逻辑已经跑完。
            #
            #   父类在生成自己的方法时，做的是同样的事：
            #     - 若父类的方法是自己实现的（用户手写/Mixin）：映射表里没有记录
            #     - 若父类的方法是从爷爷辈透传来的：父类已把「爷爷（或更上面）」
            #       写进了 XO_METHOD_INHERITED，而不是写「直接父类」
            #
            #   因此 XO_METHOD_INHERITED[$parent_fn] 里存的，永远是这个方法的
            #   「最终实现类」——不是「上一层」。一次查表，就能拿到终极目标。
            #
            #   例：Base→A→B→C，Base_speak 是真实实现
            #     A 处理时：XO_METHOD_INHERITED[A_speak]=Base
            #     B 处理时：查得 A_speak→Base，生成 B_speak() { Base_speak "$@" ; }
            #              记录 XO_METHOD_INHERITED[B_speak]=Base
            #     C 处理时：查得 B_speak→Base，生成 C_speak() { Base_speak "$@" ; }
            #   每一层都直达 Base，无需追溯，无需循环，无需 declare -f 解析函数体。
            #
            #   Mixin 同理：Mixin 注入时记录的是 M_xxx 名，子类查表也一步命中。
            local m
            # 下面这里是遍历列表，一定不能加双引号
            for m in ${XO_CLASS_METHODS[$father]} ; do
                local fn="${cls}_${m}"
                # 子类已有，跳过
                declare -F "$fn" >/dev/null && continue

                # 路径压缩：父类方法若是透传/Mixin，映射表里存的已是最终目标
                local target_cls=$father parent_fn="${father}_${m}"
                [[ -n "${XO_METHOD_INHERITED[$parent_fn]+_}" ]] &&
                    target_cls=${XO_METHOD_INHERITED[$parent_fn]}

                eval -- "${fn} () { ${target_cls}_${m} \"\$@\" ; }"
                XO_METHOD_INHERITED[$fn]=$target_cls

                # 当前类新增加的方法要更新类方法管理资源池
                XO_CLASS_METHODS[$cls]+=${XO_CLASS_METHODS[$cls]:+ }$m
            done
        fi

        # 类对象保存一份字符串缓存，用于创建实例对象的时候加速
        local -n c_obj="${cls}Obj"
        if ((BASH_GRAMMAR[at_K_var_substitution])) ; then
            eval -- 'declare -g ${cls}ObjStr="${c_obj[*]@K}"'
        else
            array_to_kv_q_str "${cls}Obj"
            declare -g "${cls}ObjStr=$REPLY"
        fi

        XO_INIT_DONE=$(( XO_INIT_DONE + 1 ))
        _xo_progress_draw
        return 0
    }
    XO_INIT_DONE=0
    (( XO_INIT_PROGRESS )) && _xo_progress_count
    x_walk_dict_tree XO_CLASS_INHER_TREE '' _xo_init_class_cb || return $?
    _xo_progress_finish
}

#-------------------------------------------------------------------------------

_xo_check_statement_match ()
{
    # 默认不校验，开发阶段这里传入1开启校验，初始化速度减慢
    local is_check=${1:-0}
    ((is_check)) || return 0

    # 取一个 Mixin/Class 的公共方法列表（去掉 Mixin_/Class_ 前缀），结果放 REPLY。
    _xo_get_methods ()
    {
        local prefix=$1

        local -a found=()
        local pattern
        printf -v pattern '!%s_[!_]*' "$prefix"
        if ((BASH_GRAMMAR[compgen_v])) ; then
            compgen -V found -A function -X "$pattern"
        else
            found=($(compgen -A function -X "$pattern"))
        fi

        # 这里必须加双引号才严谨
        # prefix="a*"
        # found=("ab_1")
        # REPLY=${found[*]#${prefix}_}   # 1
        # found=("ab_1")
        # REPLY=${found[*]#"${prefix}_"} # ab_1
        REPLY=${found[*]#"${prefix}_"}
        return 0
    }
    # ----------------------------------------------------------------------------
    # 扫描一次全局变量名，把类定义按后缀分桶缓存。
    #
    # 注意：compgen 在函数里会看到函数局部变量；过滤只按后缀保留，局部名不以
    # *StaticTemplate / *Obj 结尾就不会误入。
    _xo_scan_class_vars ()
    {
        local -a all_vars=()
        local -i _eg_on=0
        shopt -q extglob && _eg_on=1
        shopt -s extglob
        if ((BASH_GRAMMAR[compgen_v])) ; then
            compgen -V all_vars -A variable -X '!*@(StaticTemplate|Obj)'
        else
            all_vars=($(compgen -A variable -X '!*@(StaticTemplate|Obj)'))
        fi
        (( _eg_on )) || shopt -u extglob
        local v
        for v in "${all_vars[@]}" ; do
            case "$v" in
                # Mixin 声明，不是类
                # 这里扫描 Mixin 的方法然后记录下来
                # 剥离掉前缀的
                M_*StaticTemplate)
                    _xo_get_methods "${v%StaticTemplate}"
                    xo_mixin_methods[${v%StaticTemplate}]=$REPLY
                    ;;
                *StaticTemplate)
                    xo_class_tree_tmpl_vars[$v]=1
                    _xo_get_methods "${v%StaticTemplate}"
                    xo_class_methods[${v%StaticTemplate}]=$REPLY
                    ;;
                *Obj)
                    xo_class_flat_obj_vars[$v]=1
                    _xo_get_methods "${v%Obj}"
                    xo_class_methods[${v%Obj}]=$REPLY
                    ;;
            esac
        done
        return 0
    }

    _xo_words_equal () {
        local -a wa=() wb=()
        local -A A=() B=()

        read -r -a wa <<< "$1"
        read -r -a wb <<< "$2"

        local w
        for w in "${wa[@]}" ; do A["$w"]=1 ; done
        for w in "${wb[@]}" ; do B["$w"]=1 ; done

        (( ${#A[@]} == ${#B[@]} )) || return 1

        for w in "${!A[@]}" ; do
            [[ -n "${B[$w]+_}" ]] || return 1
        done
        return 0
    }

    _xo_words_has_duplicate () {
        REPLY=
        local -A seen=()
        local w
        for w in $1 ; do
            if [[ -n "${seen[$w]+_}" ]] ; then
                REPLY=$w ; return 0
            fi
            seen[$w]=1
        done
        return 1
    }

    _xo_check_no_duplicate_methods () {
        local -n _map=$1
        local k
        for k in "${!_map[@]}" ; do
            if _xo_words_has_duplicate "${_map[$k]}" ; then
                die ERR "$1[$k] duplicate method: $REPLY"
                return 1
            fi
        done
        return 0
    }

    _xo_assoc_equal() {
        _xo_assoc_equal_err_print ()
        {
            die ERR "$1 keys:${!_a[*]} $2 keys:${!_b[*]}"
        }
        local -n _a=$1 _b=$2
        # 数量不同，直接失败
        (( ${#_a[@]} == ${#_b[@]} )) || {
            _xo_assoc_equal_err_print "$@"
            return 1
        }

        local k
        for k in "${!_a[@]}" ; do
            # 先确认 key 存在；+_ 能正确处理空值
            [[ -n "${_b[$k]+_}" ]] || {
                _xo_assoc_equal_err_print "$@"
                return 1
            }

            # 值必须完全相等，注意引号
            # 这里的相等不是完全相等
            # ' a word xx '
            # 'word xx a'
            # 上面两个值认为相等，两边 trim 然后出现的单词完全一样
            # 认为相同，顺序不敏感
            _xo_words_equal "${_a[$k]}" "${_b[$k]}" || {
                die ERR "$1 key:$k value:${_a[$k]}, $2 key:$k value:${_b[$k]}"
                return 1
            }
        done
        return 0
    }

    local -A xo_class_tree_tmpl_vars=() xo_class_flat_obj_vars=() \
             xo_mixin_methods=() xo_class_methods=()
    _xo_scan_class_vars
    # 手工注册表里同一类/Mixin 的方法名不能重复；单词集合比较会去重，
    # 所以重复必须在集合比较之前单独拦截。
    _xo_check_no_duplicate_methods XO_CLASS_METHODS || return $?
    _xo_check_no_duplicate_methods XO_MIXIN_METHODS || return $?
    # 首先校验类模板和类对象申明没有遗漏和错误
    _xo_assoc_equal XO_CLASS_TREE_TMPL_VARS xo_class_tree_tmpl_vars || return $?
    _xo_assoc_equal XO_CLASS_FLAT_OBJ_VARS xo_class_flat_obj_vars || return $?
    # 校验声明的 Mixin 方法是否有遗漏
    _xo_assoc_equal XO_MIXIN_METHODS xo_mixin_methods || return $?
    # 校验声明的 类 方法是否有遗漏
    _xo_assoc_equal XO_CLASS_METHODS xo_class_methods || return $?
    return 0
}

# -------------------------对象管理部分---------------------------------------

xo_init ()
{
    # 确保 xo_init 函数只能被调用一次
    [[ -n "$_XO_INIT_CALLED" ]] && return 0

    # 开发阶段的校验，使用 compgen 来校验用户声明的类/Minxin/类对象/类模板
    # 和实际是否匹配
    # $1 传 1表示开启校验，默认不校验走快速路径
    _xo_check_statement_match "$1" || return $?

    # 保存全局的调用关系链
    _xo_init_get_class_inher_chain || return $?
    _xo_init_class || return $?
    _XO_INIT_CALLED=1
}

#-------------------------------------------------------------------------------

xo_dump_inher_chain ()
{
    [[ -n "$_XO_INIT_CALLED" ]] || {
        die ERR "xo: xo_init not called yet, XO_CLASS_INHER_TREE is empty"
        return 1
    }
    x_dump XO_CLASS_INHER_TREE '' 4 2
}

#-------------------------------------------------------------------------------

# new
# 创建对象（两个 born 入口共用同一份函数体）。
#
# 热路径 xo_obj_born <类> [参数...] 直接走这里、自动分配句柄；具名场景由
# xo_obj_born_named 走内部 --name 分支。**不要**再拆出内部实现函数：born 是最热的
# 对象操作，多一层调用就多一次固定开销（实测 ~16us/次）。
xo_obj_born ()
{
    REPLY=
    local obj='' cls
    if [[ "$1" == '--name' ]] ; then
        # 内部入口：xo_obj_born --name <句柄> <类> [参数...]
        obj=$2 cls=$3
        shift 3

        # 名字规则：OBJ_ + 字母开头 + 标识符字符，一次匹配同时验证前缀和后缀。
        # pure numeric（OBJ_11）留给自动分配。[[ ]] 内建支持 extglob，无需 shopt。
        [[ "$obj" == OBJ_[A-Za-z]*([A-Za-z0123456789_]) ]] || {
            die ERR "xo: named object '${obj}' must match"\
                    "OBJ_[A-Za-z]*([A-Za-z0123456789_])"
            return 1
        }

        # 具名句柄由用户提供，可能撞上两种已存在的东西，都必须拦：
        #   - 变量层：declare -gA 会**静默改写**已存在的变量（连标量都会被改成
        #     关联数组）。declare -p 对未设置变量是 O(1) 失败；只有真碰撞才
        #     序列化，而碰撞本来就是错误路径。不要用 [[ -v "$obj" ]]，它对
        #     关联数组永远为假。
        #   - 池子层：同名对象可能正活着。
        #
        # 匿名分支两种都不会撞：句柄来自单调递增的 XO_OBJ_SEQ，既不在变量空间，
        # 也不会在池子里，所以匿名热路径上这两条检查一步都不做。
        if declare -p "$obj" >/dev/null 2>&1 ; then
            die ERR "xo: named object '${obj}' already exists as a variable"\
                    "(bury it or pick another name)"
            return 1
        fi
        [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] && {
            die ERR "xo: object handle '${obj}' already in pool"
            return 1
        }
    else
        cls=$1
        shift

        # 前置自增：表达式值为【新值】，永远 ≥1，(( )) 返回 0，set -e 下安全。
        # 勿改回后置自增 ((XO_OBJ_SEQ++))：表达式值为【旧值】，初始若为 0
        # 会返回 1，set -e 下第一次 born 就退出。
        ((++XO_OBJ_SEQ))
        obj="OBJ_${XO_OBJ_SEQ}"
    fi

    # 1. 类必须存在（且类对象非空）
    #
    # 【为什么用 nameref + ${#arr[@]}，不用其他写法】
    # 检查「关联数组是否存在且非空」，bash 里踩过两个坑：
    #
    #   x [[ -v "$var" ]]
    #       bash 4.3+ 对数组等价于 [[ -v "$var[0]" ]]，关联数组没有键 0，
    #       永远返回 1（明明对象存在却判不存在）。
    #
    #   x [[ -n "${!var+_}" ]]
    #       同理，${!var} 展开后对关联数组检查「变量本身有没有值」，
    #       关联数组作为整体没有值，只有键值对，永远返回空。
    #
    #   O local -n ref=$var ; ((${#ref[@]}))
    #       nameref 直绑，${#ref[@]} 取元素数，非零即「存在且非空」。
    #       同时拦住「变量不存在」和「空对象」两种情况，
    #       比 declare -p（放过空对象）更严。
    # 2. 实例 = 类对象缓存字符串
    local -n cls_objstr="${cls}ObjStr"
    [[ -z "$cls_objstr" ]] && {
        die ERR "xo: class '${cls}' not defined (did you forget to declare"\
                "${cls}StaticTemplate or run xo_init?)"

        return 1
    }
    declare -gA "${obj}=($cls_objstr)"

    # 3. 登记到对象池
    XO_OBJ_POOL[$obj]=$cls

    # 4. 调 born 钩子
    "${cls}_born" "$obj" "$@" || {
        unset -v "$obj" 'XO_OBJ_POOL[$obj]'
        die ERR "xo: ${cls}_born failed for ${obj}"
        return 1
    }

    REPLY=$obj
    return 0
}

#-------------------------------------------------------------------------------

# 具名对象：用户指定 OBJ_plane, OBJ_canvas, ...（冷路径，转给上面的 --name 分支）
xo_obj_born_named () { xo_obj_born --name "$@" ; }

#-------------------------------------------------------------------------------

xo_obj_bury ()
{
    local obj=$1

    # 1. 必须是受管对象
    [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] || {
        die ERR "xo: '${obj}' is not a managed object"
        return 1
    }

    # 2. 调退役钩子（如果存在）
    # 组合对象退役等等
    #
    # 钩子解析：继承来的钩子是一层转发（Bullet_retire -> Entity_retire），
    # XO_METHOD_INHERITED 里存的正是「最终实现类」（路径压缩过），直接调它，
    # 省掉每层转发的一次函数调用。表里没有记录 = 这个类自己实现了钩子。
    local cls=${XO_OBJ_POOL[$obj]}
    local _rt=${XO_METHOD_INHERITED["${cls}_retire"]:-$cls}
    "${_rt}_retire" "$obj" || {
        die ERR "xo: ${cls}_retire failed for ${obj}"
        return 1
    }

    # 2.5 动态能力必须走 delete：对象即将销毁，但能力可能改过别的对象/
    # 世界状态（例如 Boss 的减速 buff 写在玩家身上），必须先 cleanup。
    if [[ -n "${XO_OBJ_MIXED[$obj]+_}" ]] ; then
        xo_obj_mixin_delete "$obj" || return 1
    fi

    # 3. unset 全局变量 + 从池子移除
    unset -v "$obj" 'XO_OBJ_POOL[$obj]'
    return 0
}

#-------------------------------------------------------------------------------

# ==============================================================================
# 【资源市场：hire（返聘） / fire（解聘）】
#
# 生与死仍然是 born / bury：born 从类模板反序列化出一个全新的关联数组，bury 彻底销毁。
# hire/fire 是**存储层的复用**，不改变生命语义：
#
#   born  出生   新肉体 + 进入世界
#   hire  返聘   复用待业肉体 + 重新进入世界（内部走同一个 <cls>_born）
#   fire  解聘   离开世界，肉体保留 → 资源市场
#   bury  埋葬   离开世界，肉体销毁
#
# 【硬约束：hire / fire 只用于"简单对象"】
#
#   简单对象 = 不拥有其它对象的类：子弹、敌弹、导弹、掉落、飘字都是。
#   组合对象 = 字段里持有其它对象句柄的类：目前只有 Plane（{w1}..{w5} 指向武器）。
#
#   组合对象一律用 bury，父子一起消灭。
#   绝对不要对组合对象调 fire —— retire 钩子只知道"我要离开世界了"，不知道
#   自己处在 bury 还是 fire 里：它会把子对象按 bury 处理（销毁），而父对象却
#   进了资源市场；返聘回来的父对象字段里就挂着一把悬空的子句柄。
#
#   同理，**fire 只用于匿名句柄**（OBJ_数字）。具名句柄由使用方自己管生命周期，
#   fire 之后变量还在，这个名字在 bury 之前不能再 born（会报 already exists）。
#
#   将来若真要回收组合对象，必须先扩展契约：<cls>_retire 传入出口模式
#   （bury|fire），并让 <cls>_born 重建父子关系。在那之前这条约束不做例外。
#
# 关键约束（性能）：复用时**不能全字段重置**——逐字段写回比重新解析还慢
# （实测 39 字段 469µs vs 类串解析 245µs）。所以：
#   - 类可以在类文件里直接写 `XO_RESET_FIELDS[Cls]='prev_x prev_y color'`（易变字段）；
#   - fire 只重置这些字段（3~6 个 ≈ 15~30µs）；
#   - 没声明的类退回"全字段重置"（用类 KV 串重建，仍比 born 便宜），保证正确性。
#   - 默认值直接从类对象读（`${cls}Obj["{字段}$X"]`），不需要额外的默认值表。
#
# 市场结构（O(1) 后进先出，单关联数组，避免每类一个动态变量名）：
#   XO_RES_COUNT[类]           当前存货数
#   XO_RES_MARKET["类|序号"]    句柄
#   XO_RES_LIMIT[类]           容量上限，缺省 XO_RES_LIMIT_DEFAULT
#
# 契约（和 bury 一样）：调用 fire 之前必须把句柄从调用方自己的集合里摘掉；
# 用句柄前必须查 XO_OBJ_POOL。原因是 fire 之后变量仍然存在，过期句柄会读到
# "默认值"而不是空——错误会从显式变成隐式。
#
# 其它已知边界（都是"禁止操作"，不是缺口）：
#   - **不要手动 unset / 改写 OBJ_* 变量**。整个 OBJ_ 前缀是框架保留的；
#     市场里的肉体如果被外部 unset，xo_obj_hire 会照常把它登记回池却发现变量
#     不在——这是未定义行为。销毁对象只有 xo_obj_bury 一个出口。
#   - xo_fire_clear 释放市场里的肉体（unset 对象变量）；它们早已退役、不在池中，
#     不能再 bury（bury 要求对象在池子里，且会二次执行 retire）。
#   - xo_call / xo_obj_call 是**裸分发**，不查池：对死句柄会得到 bash 的
#     "command not found: _move"。热路径上加了校验就是每对象每 tick 多一次查表，
#     所以契约是"调用方先查 XO_OBJ_POOL"。xo_obj_call_all 同理；它只读对象
#     自己的动态路由，不替调用方兜底。xo_obj_mixin_list 会检查对象是否存活。
#   - xo_obj_hire_n 中途失败会返回 1，REPLY 里是**已经返聘出来的部分**句柄。
#   - 市场键用 '|' 分隔：类名是标识符，不含 '|'，所以不会歧义。
# ==============================================================================

# 字段键：返回该字段在类对象/实例里的真实键名。
#   扁平类（FLT=1）：hp          树类（FLT=0）：{hp}$X
# fire/hire 的默认值读写走这里，两条路共用同一套键规则。
_xo_field_key ()
{
    local -n _kc="${1}Obj"
    if [[ "${_kc[{FLT}$X]:-0}" == 1 ]] ; then
        REPLY=$2
    else
        REPLY="{${2}}$X"
    fi
}

#-------------------------------------------------------------------------------

# 预处理一个类的重置清单（每类只做一次）
_xo_reset_prepare ()
{
    local cls=$1
    local list=${XO_RESET_FIELDS[$cls]-}
    if [[ -n "$list" ]] ; then
        local -n _c="${cls}Obj"
        local f k phys=''
        for f in $list ; do
            _xo_field_key "$cls" "$f" ; k=$REPLY
            if [[ -z "${_c[$k]+_}" ]] ; then
                die ERR "xo: class '${cls}' ResetFields lists unknown"\
                        "field '${f}'"
                return 1
            fi
            XO_RESET_DEF["$cls|$k"]=${_c[$k]}
            phys="${phys:+$phys }$k"
        done
        XO_RESET_DEF["|$cls"]=$phys
    else
        XO_RESET_DEF["|$cls"]=''
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 把对象的易变字段恢复成模板默认值（fire 前调用）
_xo_obj_reset_fields ()
{
    local cls=$1 obj=$2
    [[ -n "${XO_RESET_DEF["|$cls"]+_}" ]] ||
        _xo_reset_prepare "$cls" || return 1
    local list=${XO_RESET_DEF["|$cls"]-}
    if [[ -z "$list" ]] ; then
        # 安全路径：没有声明易变字段 → 用类 KV 串整体重建（等价于 born 的初始化）
        local _rs="${cls}ObjStr"
        declare -gA "${obj}=(${!_rs})"
        return 0
    fi
    local -n o=$obj
    local k
    for k in $list ; do
        o[$k]=${XO_RESET_DEF["$cls|$k"]}
    done
    return 0
}

#-------------------------------------------------------------------------------

# 解聘：对象离开世界，肉体保留进资源市场
xo_obj_fire ()
{
    local obj=$1
    [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] || {
        die ERR "xo: '${obj}' is not a managed object"
        return 1
    }
    local cls=${XO_OBJ_POOL[$obj]}

    # 1. 退役钩子：和 bury 完全同一套语义（记忆与灵魂离开世界）。
    # 解析方式同 bury：直接调「最终实现类」的钩子，跳过继承转发。
    local _rt=${XO_METHOD_INHERITED["${cls}_retire"]:-$cls}
    "${_rt}_retire" "$obj" || {
        die ERR "xo: ${cls}_retire failed for ${obj}"
        return 1
    }

    # 2. 动态能力必须走 delete：fire 后对象仍活着，
    # _cleanup 必须在本体进入市场前执行，不能只清路由。
    if [[ -n "${XO_OBJ_MIXED[$obj]+_}" ]] ; then
        xo_obj_mixin_delete "$obj" || return 1
    fi

    # 3. 恢复易变字段（此时对象还在池里，字段可读写）
    _xo_obj_reset_fields "$cls" "$obj" || return 1

    # 4. 进市场；超过容量就当场销毁，不囤货
    local -i n=${XO_RES_COUNT[$cls]:-0} \
             lim=${XO_RES_LIMIT[$cls]:-$XO_RES_LIMIT_DEFAULT}
    if (( n < lim )) ; then
        XO_RES_MARKET["$cls|$n"]=$obj XO_RES_COUNT[$cls]=$(( n + 1 ))
        unset -v 'XO_OBJ_POOL[$obj]'
    else
        unset -v "$obj" 'XO_OBJ_POOL[$obj]'
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 返聘：优先从市场捞一个，没有就 born。空市场时与 born 完全等价。
xo_obj_hire ()
{
    REPLY=
    local cls=$1
    shift
    local -i n=${XO_RES_COUNT[$cls]:-0}
    if (( n > 0 )) ; then
        local -i idx=$(( n - 1 ))
        local obj=${XO_RES_MARKET["$cls|$idx"]}
        unset -v 'XO_RES_MARKET[$cls|$idx]'
        XO_RES_COUNT[$cls]=$(( n - 1 ))
        # 顺序与 born 一致：先登记回池，再调 born 钩子（钩子可读写自己的字段）
        XO_OBJ_POOL[$obj]=$cls
        "${cls}_born" "$obj" "$@" || {
            unset -v "$obj" 'XO_OBJ_POOL[$obj]'
            die ERR "xo: ${cls}_born failed for ${obj}"
            return 1
        }
        REPLY=$obj
        return 0
    fi
    xo_obj_born "$cls" "$@"
}

#-------------------------------------------------------------------------------

# 一次返聘 N 个：省掉调用方 N 次函数调用（环形弹幕用）。REPLY=空格分隔的句柄。
xo_obj_hire_n ()
{
    local -i n=$1 i
    local cls=$2 out= h
    shift 2
    for (( i=0 ; i<n ; i++ )) ; do
        xo_obj_hire "$cls" "$@" || { REPLY=$out ; return 1 ; }
        h=$REPLY
        out+="${out:+ }$h"
    done
    REPLY=$out
    return 0
}

#-------------------------------------------------------------------------------

# 市场概况（调试/测试用）：不带参数打印全部类
xo_fire_stats ()
{
    local cls
    if [[ -n "${1:-}" ]] ; then
        printf '%-16s %s / %s\n' "$1" "${XO_RES_COUNT[$1]:-0}" \
            "${XO_RES_LIMIT[$1]:-$XO_RES_LIMIT_DEFAULT}"
        return 0
    fi
    for cls in $( printf '%s\n' "${!XO_RES_COUNT[@]}" | LC_ALL=C sort ) ; do
        printf '%-16s %s / %s\n' "$cls" "${XO_RES_COUNT[$cls]}" \
            "${XO_RES_LIMIT[$cls]:-$XO_RES_LIMIT_DEFAULT}"
    done
    return 0
}

#-------------------------------------------------------------------------------

# 清空市场：释放所有"待业肉体"并清零计数（测试/换局用）。
# 市场里的对象在 fire 时已退役、已移出池子，所以这里不再跑 retire，也不碰池子；
# 只把框架持有的最后一份引用（对象变量）释放掉，避免换局反复调用时泄漏。
xo_fire_clear ()
{
    unset -v "${XO_RES_MARKET[@]}"
    XO_RES_MARKET=() XO_RES_COUNT=()
    return 0
}

#-------------------------------------------------------------------------------

xo_class_methods_print ()
{    local cls=$1

    local -n cls_obj_var="${cls}Obj"
    ((${#cls_obj_var[@]})) || {
        die ERR "xo: class '${cls}' not defined"
        return 1
    }

    local m fn origin
    # 下面的双引号一定不能加，这里的是遍历列表
    for m in ${XO_CLASS_METHODS[$cls]} ; do
        fn="${cls}_${m}"
        if [[ -n "${XO_METHOD_INHERITED[$fn]+_}" ]] ; then
            origin=${XO_METHOD_INHERITED[$fn]}
            # 来源是 M_* → Mixin 注入；否则是父类透传
            if [[ "$origin" == M_* ]] ; then
                printf '%-24s (from mixin %s)\n' "$m" "$origin"
            else
                printf '%-24s (inherited from %s)\n' "$m" "$origin"
            fi
        else
            printf '%-24s (own)\n' "$m"
        fi
    done
}

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# 调试视图：把继承树、类属性、有效方法、类 Mixin 和 Mixin 公共方法
# 合并到一棵独立的调试树。性能不重要，禁止修改
# XO_CLASS_INHER_TREE 及其 dump 缓存。
#
# 结构：
#   {Base}
#     {@META}      SUP / FLT / CLS / OBJMIX / MIX
#     {@ATTRIBUTES} 用户字段
#     {@FUNCTIONS}  有效方法 -> own / <cls> / <M_*>
#     {@MIXINS}     类声明的 Mixin
#   {__MIXINS}
#     {M_Foo}
#       {@FUNCTIONS}
#
# @in  $1=x_dump 缩进宽度（默认 4）
# @out 无(默认只打印到标准输出)
xo_debug_classes ()
{
    [[ -n "$_XO_INIT_CALLED" ]] || {
        die ERR "xo: xo_init not called yet"
        return 1
    }

    local -i _xd_indent=${1:-4}
    local _xd_cls _xd_path _xd_prefix _xd_key _xd_val _xd_fn
    local -i _xd_flat
    local -a _xd_cls_order=()
    local -A _xd_cls_path=()

    local -A _xd_tree=()
    x_init _xd_tree "$X_TYPE_OBJ" || return $?

    _xo_debug_put () {
        x_insert_dict "_xd_tree" "$1" "$2" || {
            die ERR "xo_debug_classes: insert failed: $1"
            return 1
        }
    }

    # 树类属性可能含数组；必须走支持 [] 的 x_insert，不能用 x_insert_dict。
    _xo_debug_put_any () {
        x_insert "_xd_tree" "$1" "$2" || {
            die ERR "xo_debug_classes: insert failed: $1"
            return 1
        }
    }

    _xo_debug_collect_cb () {
        local _xd_c=${5:1:-1}
        _xd_cls_path[$_xd_c]=$6
        _xd_cls_order+=("$_xd_c")
        # 先建成 OBJECT；绝不能直接往 canonical 树的 NULL 叶子上挂。
        _xo_debug_put "$6" "$X_VALUE_NULL_OBJ"
    }

    _xo_debug_attr_cb () {
        local _xd_kind=$1 _xd_token=$5 _xd_full=$3 _xd_value=$4
        case "$_xd_token" in
            '{CLS}'|'{SUP}'|'{MIX}'|'{FLT}'|'{OBJMIX}') return 0 ;;
        esac

        local _xd_p="$_xd_attr_prefix$_xd_full"
        case "$_xd_kind" in
            "$X_NODE_KIND_LEAF"|"$X_NODE_KIND_LEAF_NULL")
                _xo_debug_put_any "$_xd_p" "$_xd_value" ;;
            "$X_NODE_KIND_OBJ"|"$X_NODE_KIND_OBJ_EMPTY")
                _xo_debug_put_any "$_xd_p" "$X_VALUE_NULL_OBJ" ;;
            "$X_NODE_KIND_ARR"|"$X_NODE_KIND_ARR_EMPTY")
                _xo_debug_put_any "$_xd_p" "$X_VALUE_NULL_ARR" ;;
        esac
    }

    x_walk_dict_tree XO_CLASS_INHER_TREE '' _xo_debug_collect_cb || return $?

    for _xd_cls in "${_xd_cls_order[@]}" ; do
        _xd_path=${_xd_cls_path[$_xd_cls]}
        local -n _xd_co="${_xd_cls}Obj"

        _xd_flat=0
        [[ -n "${XO_CLASS_FLAT_OBJ_VARS[${_xd_cls}Obj]+_}" ]] && _xd_flat=1

        # ---- {@META}：直接使用类对象的原始元键 ----
        _xd_prefix="${_xd_path}{@META}$X"
        _xo_debug_put "${_xd_prefix}{SUP}$X" "${_xd_co[{SUP}$X]:-}"
        _xo_debug_put "${_xd_prefix}{FLT}$X" "${_xd_co[{FLT}$X]:-$_xd_flat}"
        _xo_debug_put "${_xd_prefix}{CLS}$X" "$_xd_cls"
        _xo_debug_put "${_xd_prefix}{OBJMIX}$X" "${_xd_co[{OBJMIX}$X]:-}"
        _xo_debug_put "${_xd_prefix}{MIX}$X" "${_xd_co[{MIX}$X]:-}"

        # ---- {@ATTRIBUTES} ----
        _xd_prefix="${_xd_path}{@ATTRIBUTES}$X"
        _xo_debug_put "$_xd_prefix" "$X_VALUE_NULL_OBJ"

        if ((_xd_flat)) ; then
            local -a _xd_kv=()
            for _xd_key in "${!_xd_co[@]}" ; do
                # 元键按完整物理键精确过滤，不能靠“含 $X”误判用户键。
                [[ -n "${XO_FLAT_META[$_xd_key]+_}" ]] && continue
                _xd_kv+=("{${_xd_key}}" "${_xd_co[$_xd_key]}")
            done
            if ((${#_xd_kv[@]})) ; then
                x_insert_token_dict "_xd_tree" "" "$_xd_prefix"\
                                    "${_xd_kv[@]}" || return $?
            fi
        else
            # 树类：只复制用户字段，过滤类元数据。
            local _xd_attr_prefix=$_xd_prefix
            x_walk "${_xd_cls}Obj" '' _xo_debug_attr_cb || return $?
        fi

        # ---- {@FUNCTIONS} ----
        _xd_prefix="${_xd_path}{@FUNCTIONS}$X"
        _xo_debug_put "$_xd_prefix" "$X_VALUE_NULL_OBJ"
        for _xd_fn in ${XO_CLASS_METHODS[$_xd_cls]:-} ; do
            _xd_key="${_xd_cls}_${_xd_fn}" _xd_val='own'
            if [[ -n "${XO_METHOD_INHERITED[$_xd_key]+_}" ]] ; then
                _xd_val=${XO_METHOD_INHERITED[$_xd_key]}
            fi
            _xo_debug_put "${_xd_prefix}{${_xd_fn}}$X" "$_xd_val"
        done

        # ---- {@MIXINS} ----
        _xd_prefix="${_xd_path}{@MIXINS}$X"
        _xo_debug_put "$_xd_prefix" "$X_VALUE_NULL_OBJ"
        for _xd_fn in ${_xd_co[{MIX}$X]:-} ; do
            _xo_debug_put "${_xd_prefix}{${_xd_fn}}$X" '1'
        done
    done

    # ---- 根级 Mixin 公共方法 ----
    local _xd_mixins_root="{__MIXINS}$X"
    _xo_debug_put "$_xd_mixins_root" "$X_VALUE_NULL_OBJ"
    for _xd_cls in "${!XO_MIXIN_METHODS[@]}" ; do
        _xd_path="${_xd_mixins_root}{${_xd_cls}}$X"
        _xo_debug_put "$_xd_path" "$X_VALUE_NULL_OBJ"
        _xd_prefix="${_xd_path}{@FUNCTIONS}$X"
        _xo_debug_put "$_xd_prefix" "$X_VALUE_NULL_OBJ"
        for _xd_fn in ${XO_MIXIN_METHODS[$_xd_cls]} ; do
            _xo_debug_put "${_xd_prefix}{${_xd_fn}}$X" 'own'
        done
    done

    x_dump "_xd_tree" '' "$_xd_indent" 2

    return 0
}

#-------------------------------------------------------------------------------

# xo_call — 实例方法调用（热路径，每帧数十次，紧凑写法是有意的）
# $1=对象句柄  $2=方法名  $3..=方法参数
# 方法名约定：${{CLS}}_${方法名}，如 Dog_speak
#
# 类名直接取自对象池：XO_OBJ_POOL[$obj] 在 _xo_obj_born_impl 里写入、
# 在 load_game 里按 {CLS} 重建，与 {CLS} 恒等。省掉「nameref 绑定 +
# 一次关联数组取值 + 解绑」三件事，热路径每次调用少约 1/3 开销。
# 不再依赖 local -n 的自动释放（bash 4.4+），无兼容性代价。
xo_call () { "${XO_OBJ_POOL[$1]}_${2}" "$1" "${@:3}" ; }

#-------------------------------------------------------------------------------

# 直接调用类方法的最终实现，省掉 <Cls>_<method> 透传层。
# d = direct；只覆盖类方法和类级 Mixin，对象级 Mixin 仍用 xo_obj_call。
# XO_METHOD_INHERITED 有记录 = 最终实现类/Mixin；无记录 = 当前类自己实现。
# 与 xo_call 行为等价，不是幂等。
xo_dcall ()
{
    "${XO_METHOD_INHERITED[${XO_OBJ_POOL[$1]}_${2}]:-${XO_OBJ_POOL[$1]}}_$2"\
        "$1" "${@:3}"
}

#-------------------------------------------------------------------------------

# 调用当前类方法定义类的父类同名实现。
# @in  $1=对象句柄  $2..=转发给父类方法的参数
# 仅做同名 super call，不是通用父类方法调用器；方法名不从外部传入。
# 以调用者函数名 <Class>_<method> 反推方法定义类和方法名，查询该类的 {SUP}$X，
# 再调用父类同名方法的有效包装器。方法被继承到子类对象上时仍以定义类为准。
# 仅支持类自身的 <Class>_<method> 方法；Mixin 方法没有类定义上下文，不支持。
# 不参与 Mixin 解析，不查 {MIX}，也不沿 Mixin MRO 寻找下一个实现。
# @ret 父类方法的返回状态；父类没有对应方法时返回 1。
xo_super ()
{
    # FUNCNAME[1] 是调用 xo_super 的方法体函数名，例如 Plane_retire。
    # 方法被继承到子类对象上执行时，它仍是方法定义类的函数名（Plane_retire），
    # 而不是子类包装器（PlaneHornet_retire）；这正好给出方法定义类。
    local caller=${FUNCNAME[1]-} owner method parent_method

    # xo_super 只应在类方法体内直接调用。函数名、类对象、方法注册和合法父类
    # 都由框架命名约定与 xo_init 保证；Base / BaseX 是框架控制类，不属于
    # 用户扩展面，也不会从其中调用 xo_super。
    # 类名采用大驼峰且不含下划线，第一个下划线一定是类名和方法名的分隔符。
    # 方法名本身可以含下划线；例如 SuperB_damage_tick 拆成 SuperB + damage_tick。
    owner=${caller%%_*} method=${caller#*_}
    local -n _xs_owner="${owner}Obj"
    parent_method="${_xs_owner[{SUP}$X]}_${method}"
    declare -F "$parent_method" >/dev/null || {
        die ERR "xo_super: parent of class ${owner@Q} has no method ${method@Q}"
        return 1
    }
    "$parent_method" "$@"
}

#-------------------------------------------------------------------------------

#返回某个对象的类
#这个函数没有多大意义，直接读取就好
xo_class_of () { REPLY=${XO_OBJ_POOL[$1]} ; }


#-------------------------------------------------------------------------------

#返回某个对象是否属于某类
xo_is_a ()
{
    local obj=$1 expect=$2
    # 不是受管对象（已销毁或非法），返回 1
    [[ -z "${XO_OBJ_POOL[$obj]+_}" ]] && return 1
    local cls=${XO_OBJ_POOL[$obj]}

    while [[ -n "$cls" ]] ; do
        [[ "$cls" == "$expect" ]] && return 0
        [[ "$cls" == 'Base' ]] && break
        local -n c=${cls}Obj
        cls=${c[{SUP}$X]}
    done
    return 1
}


#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
#                      【对象级 Mixin（动态能力）】
#
# 类级 {MIX} 在 xo_init 时注入一次、全类共享，那部分逻辑本补丁完全不碰；这里补的是
# 「只作用于单个对象」的一层，运行期可增可删。不生成也不注销任何函数：状态只有对象
# 字段 {OBJMIX}、方法缓存、分派表、持有集合，所以「创建快、消灭快」都只是几次数组读写。
#
#   分派   xo_obj_call obj method
#            ├─ 命中 XO_OBJ_METHOD["obj|method"] → M_<mixin>_<method>
#            └─ 未命中 → 回落类的 xo_call（无动态能力的对象行为与 xo_call 相同）
#
#   优先级 {OBJMIX} 列表靠前的先赢（与 {MIX} 语义一致）；删除后自动回退给下一个。
#
#   增删   xo_obj_mixin_add obj M_A [M_B ...]     按顺序注入，幂等，可一次加一组
#          xo_obj_mixin_delete obj [M_A ...]      不给参数 = 全部卸载
#
#   生命周期钩子（可选；方法名以 _ 开头 = 私有，不参与路由注入，多个能力同时实现也不会覆盖）：
#          _init     obj    注入完成后立刻调用：初始化状态 + "获得即生效"的效果
#          _cleanup  obj    删除/销毁前调用一次：清理状态 + 撤回对象外影响
#     完整函数名 = M_<mixin>_<方法名>，即 M_Xxx__init / M_Xxx__cleanup。
#     _init 里可以自卸（一次性能力放完就调 xo_obj_mixin_delete 删掉自己），
#     所以 add 的列表循环每轮都会重读 {OBJMIX}。
#     delete/fire/bury 都会调 _cleanup；对象自身字段消失不能替代对象外清理。
#
#   约定（框架不强制，靠 review 与测试兜底）：
#     - 有对象状态的能力：_init / _cleanup **成对实现**——进时建状态，出时清状态；
#     - 无状态能力：至少实现 _init（获得即生效），或提供公共方法；
#     - 框架只强制一条：mixin 必须至少有一个公共方法或一个 _init，否则拒绝注入
#       （防止拼错名字的空 mixin 静默生效）。
#
# 边界：
#   - 热路径继续用 xo_call（零额外开销），只有需要动态能力的调用点用 xo_obj_call
#   - bury 也走 xo_obj_mixin_delete，先 cleanup 再销毁；具名句柄重用不串味
#   - {OBJMIX} 是纯运行时状态，但类模板必须声明空字段 '{OBJMIX} => '（值留空）：
#     节点进了类对象，运行期直接赋值才与对象树一致（x_walk/x_dump 才看得见）
#   - born 不注入任何能力：初始能力由调用方在 born 之后自行 add（用现成的 _born 钩子）
#-------------------------------------------------------------------------------



#-------------------------------------------------------------------------------

# 内部：只删路由表项，不动 {OBJMIX}。
# 当前只由 add 在 {OBJMIX} 为空时做防呆调用：清掉具名句柄重用残留的旧路由。
# 外部活体摘能力请用 xo_obj_mixin_delete（它会先调 _cleanup）。
_xo_obj_mixin_drop_table ()
{
    local obj=$1 k
    [[ -n "$obj" ]] || {
        die ERR "_xo_obj_mixin_drop_table: empty object handle"
        return $X_RET_ENUM_KEY_IS_INVALID
    }

    # 多操作数一次 unset，避免逐方法命令调度；方法名是运行时数据，
    # 不用 eval + 大括号扩展（那只适合静态字面量）。
    local -a drop_keys=()
    for k in ${XO_OBJ_METHOD[$obj]} ; do
        drop_keys+=("XO_OBJ_METHOD[$obj|$k]" "XO_OBJ_METHOD[$obj||$k]")
    done
    if (( ${#drop_keys[@]} )) ; then
        unset -v "${drop_keys[@]}"
    fi
    unset -v 'XO_OBJ_METHOD[$obj]' 'XO_OBJ_MIXED[$obj]'
    return 0
}

#-------------------------------------------------------------------------------

# 给对象注入一个或多个 Mixin：xo_obj_mixin_add OBJ M_A [M_B ...]
#
# 语义：
#   1) 按参数顺序注入，{OBJMIX} 的顺序就是优先级：同名方法先加先赢。
#   2) 幂等：对象已持有某个 Mixin 时跳过它、**不重复调 _init**
#      （否则会把正在倒计时的状态重置）。
#   3) 同一次调用里重复列同一个名字是调用方错误，直接报错；
#      不要用重复参数来“再触发一次”，那属于误用。
#   4) 每个成功注入的 Mixin 在注册完成后立刻调它的 _init（若存在）。
#      _init 里允许自卸（放完就调 xo_obj_mixin_delete 删自己），所以循环每轮都重读
#      {OBJMIX}：既不会把已自卸的能力拼回名单（复活），也不会丢掉同批后面要加的能力。
#   5) 想去掉能力用 xo_obj_mixin_delete；想**再次获得**一次性能力，请在另一次 add
#      调用里加——那时它已不在名单里，不算"已持有"。
#
# 一句话总结：
#   持续性能力：add 一次与 add 多次**完全等价**（幂等，_init 只跑一次）。
#   一次性能力：分开的调用会再触发一次（比如下个阶段再放一条电网）；
#              同一次调用里重复列同名是错误。
#
# 契约：使用方类模板必须声明空字段 '{OBJMIX} => '，否则这里直接拒绝注入。
xo_obj_mixin_add ()
{
    local obj=$1 ; shift
    (( $# )) || {
        die ERR "xo: mixin add needs at least one mixin name" ; return 1
    }

    [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] || {
        die ERR "xo: mixin add on unknown object '${obj}'"
        return 1
    }

    # 契约：类模板必须声明 '{OBJMIX} => '（空值）。漏声明时字段不在对象树里，
    # x_walk/x_dump 会看不见它，所以这里直接报错而不是悄悄写一个野字段。
    # 一次调用只校验一次（列表形式也是同一个类）。
    local _cls=${XO_OBJ_POOL[$obj]}
    local -n _co="${_cls}Obj"
    if [[ -z "${_co[{OBJMIX}$X]+_}" ]] ; then
        die ERR "xo: class '${_cls}' must declare '{OBJMIX} => ' to use"\
                "object mixins"
        return 1
    fi

    # 同一次调用里重复传同一个 Mixin 是调用方错误，先拒绝，避免半注入。
    local mixin methods m
    local -A seen=()
    for mixin in "$@" ; do
        if [[ -n "${seen[$mixin]+_}" ]] ; then
            die ERR "xo: duplicate mixin '${mixin}' in one add call"
            return 1
        fi
        seen[$mixin]=1
    done

    local -n _om=$obj
    local list=${_om["{OBJMIX}$X"]}

    # 对象当前没有任何动态 Mixin：先清掉可能残留的旧路由（具名句柄重用场景）
    [[ -z "$list" ]] && _xo_obj_mixin_drop_table "$obj"

    for mixin in "$@" ; do
        # 每轮重新读名单：_init 里允许自卸（一次性能力放完就删自己），列表会变
        list=${_om["{OBJMIX}$X"]}
        # 幂等：已持有 → 跳过（不重复 init，避免把正在倒计时的状态重置）
        [[ " $list " == *" $mixin "* ]] && continue

        # 校验混入的Mixin和当前类的扁平属性是否匹配
        _xo_check_mixin_to_class_match "$_cls" "$mixin" || return $?

        methods=${XO_MIXIN_METHODS[$mixin]}
        # 只提供钩子、没有公共方法的能力也允许：它"获得即生效"，不对外提供可调
        # 用能力。
        # 但"既无公共方法又无 _init"的 Mixin 必然是名字写错，拒绝注入（否则会静
        # 默生效的空壳）。
        if [[ -z "$methods" ]] &&
            ! declare -F "${mixin}__init" >/dev/null ; then
            die ERR "xo: mixin '${mixin}' has neither public methods"\
                    "(M_${mixin}_*) nor _init"
            return 1
        fi

        for m in $methods ; do
            # 观察者路由：同名方法的所有提供者都保留，按加入顺序排列，
            # 供 xo_obj_call_all 直接遍历；覆盖路由仍然只保留先赢者。
            if [[ -n "${XO_OBJ_METHOD["$obj|$m"]+_}" ]] ; then
                XO_OBJ_METHOD["$obj||$m"]+=" ${mixin}_${m}"
            else
                XO_OBJ_METHOD["$obj|$m"]="${mixin}_${m}"
                XO_OBJ_METHOD["$obj||$m"]="${mixin}_${m}"
                # 这里不需要判断是否重复,因为总是和 "$obj|$m" 配对
                XO_OBJ_METHOD[$obj]+=${XO_OBJ_METHOD[$obj]:+ }$m
            fi
        done

        # ${list:+$list } 在 list 非空时展开成 "list "，否则为空串
        _om["{OBJMIX}$X"]="${list:+$list }$mixin"
        XO_OBJ_MIXED[$obj]=1

        # 注册完成后再初始化（_init 是私有方法名，只在这里调用，不参与路由注入；
        # init 里可以安全读写自己的字段，也可以查询其它能力）
        if declare -F "${mixin}__init" >/dev/null ; then
            "${mixin}__init" "$obj"
        fi
    done
    return 0
}

#-------------------------------------------------------------------------------

# 卸载对象的动态 Mixin；不给参数 = 全部卸载。
# 同一次调用里重复传同一个名字是调用方错误，直接报错。
# 每个「确实持有、且要被删掉」的 Mixin 先调 _cleanup（此刻还在册，能正常读写字段），
# 再摘名单并重解析路由：否则当初被先加先赢跳过的方法不会回来。
xo_obj_mixin_delete ()
{
    local obj=$1 ; shift

    [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] || {
        die ERR "xo: mixin delete on unknown object '${obj}'"
        return 1
    }

    local -n _om=$obj
    local list=${_om["{OBJMIX}$X"]}
    local -a drop=() keep=()
    local d
    if (( $# )) ; then
        # 同一次调用里重复传同一个 Mixin 是调用方错误，直接拒绝。
        local -A _seen_drop=()
        for d in "$@" ; do
            if [[ -n "${_seen_drop[$d]+_}" ]] ; then
                die ERR "xo: duplicate mixin '${d}' in one delete call"
                return 1
            fi
            _seen_drop[$d]=1
        done
        drop=("$@")
    else
        drop=($list)
    fi

    # 空名单没有能力可摘；路由为空是 add/delete 维持的不变量。
    [[ -n "$list" ]] || return 0

    # 先清理状态（幂等：没持有过的 Mixin 不会触发 cleanup）
    for d in "${drop[@]}" ; do
        [[ " $list " == *" $d "* ]] || continue
        # 此刻还在册，钩子能正常读写字段
        if declare -F "${d}__cleanup" >/dev/null ; then
            "${d}__cleanup" "$obj"
        fi
    done

    # 从 {OBJMIX} 里摘掉要删的 Mixin，保留其余顺序
    local x hit
    for x in $list ; do
        hit=0
        for d in "${drop[@]}" ; do
            [[ "$x" == "$d" ]] && { hit=1 ; break ; }
        done
        (( hit )) || keep+=("$x")
    done
    _om["{OBJMIX}$X"]="${keep[*]}"

    # 删掉一个方法时，按空格边界精确移除。
    # 两个空格在引号外，负责边界；"$m" 在引号内，避免方法名被当 pattern 展开。
    local m pick k methods_d mlist obs
    mlist=${XO_OBJ_METHOD[$obj]-}
    # 被删掉的 Mixin
    for d in "${drop[@]}" ; do
        # 没持有过的 Mixin 不参与路由重解析，否则会误删别人的方法
        [[ " $list " == *" $d "* ]] || continue
        methods_d=${XO_MIXIN_METHODS[$d]}
        # 它提供过的每个方法
        for m in $methods_d ; do
            pick=''
            # 剩下的 Mixin，按名单原顺序
            for k in "${keep[@]}" ; do
                # 找到第一个能提供 m 的就接任；keep 的顺序就是优先级
                [[ " ${XO_MIXIN_METHODS[$k]} " == *" $m "* ]] && {
                    pick=$k ; break
                }
            done
            if [[ -n "$pick" ]] ; then
                # 有人接任
                XO_OBJ_METHOD["$obj|$m"]="${pick}_${m}"
                [[ " $mlist " == *" $m "* ]] || mlist="${mlist:+$mlist }$m"
            else
                # 没人接任，路由消失
                unset -v 'XO_OBJ_METHOD[$obj|$m]'
                if [[ " $mlist " == *" $m "* ]] ; then
                    mlist=" $mlist " mlist=${mlist/ "$m" / } \
                    mlist=${mlist# } mlist=${mlist% }
                fi
            fi

            # 观察者路由：删掉这个 Mixin 自己的实现，保留其它提供者
            obs=${XO_OBJ_METHOD["$obj||$m"]-}
            [[ -n "$obs" ]] || continue
            obs=" $obs " obs=${obs/ "${d}_${m}" / } obs=${obs# } obs=${obs% }
            if [[ -n "$obs" ]] ; then
                XO_OBJ_METHOD["$obj||$m"]=$obs
            else
                unset -v 'XO_OBJ_METHOD[$obj||$m]'
            fi
        done
    done

    if [[ -n "$mlist" ]] ; then
        XO_OBJ_METHOD[$obj]=$mlist
    else
        unset -v 'XO_OBJ_METHOD[$obj]'
    fi
    if (( ${#keep[@]} )) ; then
        XO_OBJ_MIXED[$obj]=1
    else
        unset -v 'XO_OBJ_MIXED[$obj]'
    fi
    return 0
}

#-------------------------------------------------------------------------------

# 查询对象的动态 Mixin 列表（空格分隔，可能为空），结果放 REPLY。
# 对象必须仍在池中；fire 后变量还在但对象已不存活，会失败。
xo_obj_mixin_list ()
{
    local obj=${1:-}
    REPLY=
    [[ -n "${XO_OBJ_POOL[$obj]+_}" ]] || {
        die ERR "xo: mixin list on unknown object '${obj}'"
        return 1
    }
    local -n _om=$obj
    REPLY=${_om["{OBJMIX}$X"]}
    return 0
}

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
#            【两种对象级分派：覆盖语义 vs 观察者语义】
#
# 对象级 Mixin 允许一个对象同时挂多个能力，于是"调用同名方法"有两种截然不同的语义，
# 框架给出两个函数，用哪个取决于调用点需要的语义 —— 选错会静默丢功能。
#
#   xo_obj_call  obj method [args]      覆盖语义：只跑一个（先赢）
#   xo_obj_call_all obj method [args]   观察者语义：每个持有者都跑一次
#
# ── xo_obj_call：能力查询 / 虚函数覆盖 ───────────────────────────────────────
#   分派：XO_OBJ_METHOD["obj|method"] 命中 → M_<mixin>_<method>
#         未命中 → 回落到类方法 <CLS>_<method>（xo_call 的路径）
#   语义：{OBJMIX} 列表里最靠前的、能提供该方法的 Mixin 赢；删掉它，下一个接任；
#         没人能提供就回落到类方法。
#   适用：你只关心"这个对象现在能不能做某件事"，且做一次就够。
#         例：玩家的技能槽查 <CLS>_use_skill、单个一次性效果、
#             "取某个能力的最新实现"这类覆盖式扩展点。
#   不适用：钩子（初始化/每 tick 维护），因为后面的能力会被静默吞掉。
#
# ── xo_obj_call_all：钩子 / 观察者 ───────────────────────────────────────────
#   分派：XO_OBJ_METHOD["obj||method"] 是方法的提供者列表，按加入顺序排列；
#         逐个直接调用 M_<mixin>_<method>，不回落类方法。
#   语义：所有持有者都跑，顺序 = 提供者加入顺序（所以能力的执行顺序可预期）。
#   适用：多个能力要各自维护自己的状态、每个都必须被调用到。
#         例：Boss 增益系统的 buff_tick 钩子（周期无敌、发射导弹、推进回血窗口），
#             每个能力都实现了它，用 xo_obj_call 会只跑第一个，
#             表现为"第二个能力完全没有效果"——这正是当初加这个函数的原因。
#         获得/失去能力不靠这个函数：那两条路径由 xo_obj_mixin_add/delete
#         直接调用各能力的 _init/_cleanup（见上文对象级 Mixin 一节）。
#   注意：它不调用类方法。若类侧也要参与，类侧应自己调用 xo_obj_call_all。
#
# 共同约束：
#   - 遍历的是 add/delete 维护的观察者路由表，不依赖 {OBJMIX} 本身；
#     名单为空时是一次空循环（零成本路径）
#   - 能力在自己的回调用 xo_obj_mixin_delete/xo_obj_mixin_add 改名单是安全的：
#     本次遍历用的是路由表快照（for 循环已展开），新增的能力下一轮才生效
#   - 两者都不做字段注入、不改 {CLS}/{SUP}/{MIX}
#   - 热路径（子弹移动等）继续用 xo_call，不要用这两个
#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------

# 能力查询 / 覆盖语义：只跑一个（{OBJMIX} 里最先提供该方法的 Mixin），未命中回落类方法。
xo_obj_call () { "${XO_OBJ_METHOD[$1|$2]:-${XO_OBJ_POOL[$1]}_$2}" "$1" "${@:3}" ; }

#-------------------------------------------------------------------------------

# 钩子 / 观察者语义：按注册顺序，把每个持有者自己的实现都跑一次。
# 观察者路由在 add/delete 时维护，调用时不再遍历 {OBJMIX}，也不需要 nameref。
xo_obj_call_all ()
{
    local m
    for m in ${XO_OBJ_METHOD[$1||$2]} ; do
        "$m" "$1" "${@:3}"
    done
    return 0
}

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# xo_set xo_qset xo_get 对于扁平类来说完全没有意义
# 因为扁平类就是直接的关联数组读取和写入，没有{}和$X
# 本身已经足够轻量，不需要再封装
#
#-------------------------------------------------------------------------------
#                      属性写入部分
# 【关于多层属性】
#   本框架不提供多层属性的语法糖。如需写入 {a}$X{b}$X{c}$X：
#   - 批量写同一前缀 → x_qinserts
#   - 单点写完整路径 → x_insert_dict / x_insert
#   - 写深层路径的扁平键 -> x_insert_token_dict
#   在 OOP 中，推荐用「对象组合（存句柄）」代替深层嵌套路径。
#-------------------------------------------------------------------------------
# xo_set — 一层属性的【安全设置】语法糖
#   xo_set $obj attr1 = value1 attr2 = value2
#   或者更加好看一点
#   xo_set $obj attr1 = value1\
#               attr2 = value2
#
# 【用途】消除满屏的 {attr}$X 视觉污染。
#
# 【机制】
#   属性已存在：直接赋值 o[{attr}$X]=$value（快）
#   属性不存在：走 x_insert 创建节点并维护 x_tree 结构（慢，但安全）
#
# 【适用场景】
#   类初始化、低频业务逻辑、动态添加新属性。
#
# 【禁忌】禁止在每帧执行的高频热路径（如游戏主循环）中使用。
#         内部循环 + shift 有开销，且不存在属性时调 x_insert 极慢。
#         如果在热路径，请直接写原生 o[{attr}$X]=$value。
#-------------------------------------------------------------------------------
xo_set ()
{
    local -n o=$1
    local on=$1
    shift
    while ((${#})) ; do
        if [[ -n "${o[{$1}$X]+_}" ]] ; then
            o[{$1}$X]=$3
        else
            x_insert "$on" "{$1}$X" "$3" || {
                die ERR "Obj:${on} set ${1}=${3} fail."
                return 1
            }
        fi
        shift 3
    done
    return 0
}

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# xo_qset — 一层属性的【快速设置】语法糖
#   xo_qset $obj attr1 = value1 attr2 = value2
#   或者更加好看一点
#   xo_qset $obj attr1 = value1\
#               attr2 = value2
#
# 【用途】消除满屏的 {attr}$X，且追求极致速度。
#
# 【机制】
#   直接赋值 o[{attr}$X]=$value，零校验、零结构维护。
#
# 【适用场景】
#   已知属性必定存在的中低频更新（如每秒几次的物理状态同步）。
#
# 【致命警告：不能无脑调用！】
#   1. 属性必须存在：如果不存在，会写入“幽灵键”（有值但无 .c/.s 映射），
#      x_dump 和 x_walk 根本遍历不到，树结构会静默损坏。
#   2. 禁止在每帧执行的高频热路径中使用：
#      内部循环 + shift 的开销，比直接写 o[{attr}$X]=$value 大得多。
#      游戏主循环里，请老老实实写原生赋值！
#-------------------------------------------------------------------------------
xo_qset ()
{
    local -n o=$1
    shift
    while ((${#})) ; do
        o[{$1}$X]=$3 ; shift 3
    done
    return 0
}

#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# xo_get — 一层属性的批量读取语法糖
#
# 【框架保留名】本函数内部引用名为 `_xo_obj`。
#   调用方的接收变量名严禁使用 `_xo_obj`，除此之外任何名字（包括 `o`）都安全。
#
# 【用法】
#   xo_get $obj  key1 :- var1 \
#                key2 :- var2 \
#                key3 :- var3
#-------------------------------------------------------------------------------
xo_get ()
{
    local -n _xo_obj=$1
    shift
    while (($# >= 3)) ; do
        printf -v "$3" '%s' "${_xo_obj[{$1}$X]}"
        shift 3
    done
    return 0
}

#-------------------------------------------------------------------------------

return 0


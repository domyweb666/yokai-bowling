class_name GameConfig
extends Resource
## 所有可調數值都放這裡。在編輯器點 config/default_config.tres 就能改。

@export_group("球道")
@export var lane_width := 5.0
@export var lane_far_z := -42.0
@export var lane_near_z := 5.0
## 妖怪站著走過這條線就滅一盞燈籠
@export var warn_line_z := 0.0
## 兩側護欄的高度（外觀）。設 0 就沒有護欄
@export var rail_height := 0.5
## 球撞到兩側護欄的彈性：0 貼著牆滑，1 幾乎不減速彈回來
@export var bumper_bounce := 0.8
## 關掉時兩側和後方有只擋妖怪的隱形牆，妖怪只能靠同類相撞封印。
## 打開就恢復「撞出球道也會消失」的規則
@export var ringout_enabled := false
## 隱形牆高度
@export var wall_height := 6.0
## 掉到這個高度以下算出界
@export var fall_out_y := -2.0

@export_group("回合制玩法")
## 新玩法：撞倒就收伏、丟一球妖怪才走一步。由暫停選單的開關決定，這裡改了沒用
var turn_mode := false
## 第一排站在哪
@export var turn_front_z := -14.0
## 前後排、左右隔多遠。越開越難連著倒
@export var turn_row_spacing := 1.9
@export var turn_col_spacing := 1.1
## 第 6 關起，一般妖怪換成赤鬼的機率，每關加一點
@export var turn_tough_from := 6
@export var turn_tough_step := 0.06
@export var turn_tough_max := 0.6
## 每回合往前跳幾公尺、跳多久
@export var turn_step := 3.2
## 每關多跳多少、最多跳多遠。這是回合制最主要的難度旋鈕
@export var turn_step_grow := 0.3
@export var turn_step_max := 7.2
@export var turn_step_time := 0.45
## 一球最多等幾秒
@export var turn_roll_max := 5.0
## 倒下後幾秒收走
@export var turn_fell_time := 0.8
## 同類相撞的爆炸：多遠、多大力、往上掀多少
@export var turn_burst_radius := 1.1
@export var turn_burst_impulse := 3.0
@export var turn_burst_up := 2.0
## 提燈小僧的爆炸
@export var turn_bomb_radius := 1.9
## 百鬼夜行可以連丟幾球、每收一隻加多少妖力
@export var turn_frenzy_throws := 3
@export var turn_frenzy_gain := 4.0
## 鐵球有多重（倍）、分身球裂開後的角度
@export var iron_mass := 5.0
@export var split_degrees := 13.0

@export_group("鏡頭")
## 用哪一組鏡頭（0 起算）。各組的數字在 shrine_scene.gd 的 CAM_PRESETS，5 是定案的 F
@export var cam_preset := 5

@export_group("球")
@export var ball_radius := 0.45
@export var ball_mass := 6.0
@export var ball_speed := 17.0
@export var ball_start_z := 3.2
## 投球冷卻（秒）
@export var throw_cooldown := 0.7
@export var ball_lifetime := 6.0

@export_group("滑動發射")
## 出手角度上限（度）
@export var aim_max_degrees := 30.0
## 球的起點最多離中線多遠
@export var start_x_max := 1.8
## 滑得最慢和最快時的球速
@export var throw_speed_min := 14.0
@export var throw_speed_max := 23.0
## 多慢算最慢、多快算最快（每秒滑過幾個畫面高）
@export var flick_slow := 0.4
@export var flick_fast := 2.4
## 至少要往上滑多少才算投球（畫面高的比例）
@export var swipe_min := 0.04
## 手指的線最遠算到球道前方幾公尺
@export var swipe_far := 34.0
## 彎度上限
@export var curve_max := 0.03

@export_group("妖怪")
@export var yokai_mass := 1.5
@export var advance_speed := 1.5
## 每過一波加多少。這是最主要的難度旋鈕（用 tools/sim.sh 量過）
@export var advance_speed_step := 0.5
@export var advance_speed_max := 12.0
## 冰符生效時是 0，平常是 1。遊戲中由 Main 改
var march_scale := 1.0
## 球撞妖怪、妖怪互撞都由物理引擎依質量、速度、角度計算，這裡只調材質
## 彈性：越高撞了彈得越遠
@export var yokai_bounce := 0.3
## 倒下的妖怪速度高於這個值，撞到站著的才會把牠撞倒
@export var topple_min_speed := 0.8
@export var knock_spin := 1.2
## 速度上限，避免飛出畫面
@export var max_linear_speed := 24.0
@export var max_angular_speed := 12.0
## 速度低於這個值、持續 rest_time 秒算倒地
@export var rest_speed := 0.6
@export var rest_time := 0.4
## 倒地後幾秒站起來
@export var getup_delay := 2.5
@export var getup_duration := 0.35

@export_group("特殊瓶身")
## 從第幾關開始出現、每隻妖怪變成特殊瓶身的機率（每關再加一點）
@export var trait_from_round := 3
@export var trait_chance := 0.12
@export var trait_chance_step := 0.02
@export var trait_chance_max := 0.4
## 急行瓶走多快（倍）
@export var swift_scale := 1.6
## 鐵瓶裂開後多久內不會再被打倒（秒）
@export var iron_grace := 0.45
## 爆瓶被打到之後幾秒爆炸、炸多大
@export var bomb_delay := 0.3
@export var bomb_radius := 2.6
@export var bomb_impulse := 6.0
@export var bomb_up := 3.5

@export_group("封印與連鎖")
## 同一球先後碰到兩隻同類也會封印（用球把牠們串起來）。關掉就只剩同類互撞
@export var link_enabled := true
## 被打飛的妖怪速度要高於這個值，碰到同類才會封印
@export var seal_min_speed := 1.2
@export var shock_radius := 1.9
@export var shock_impulse := 4.5
@export var shock_up := 3.0
## 連鎖視窗（秒）
@export var chain_window := 1.5

@export_group("分數")
@export var seal_score := 100
@export var ringout_score := 30
@export var boss_score := 1000
## 把場上妖怪清光的獎勵
@export var clear_score := 500
## 一球清空（全倒）、兩球清空（補中）、每顆沒用到的球
@export var strike_score := 2000
@export var spare_score := 800
@export var ball_left_score := 150
## 撐過一夜
@export var night_score := 5000
@export var lives := 3
## 滅一盞燈籠之後，幾秒內再有妖怪過線不扣
@export var mercy_time := 1.2

@export_group("百鬼夜行")
@export var frenzy_max := 260.0
## 每次封印加多少妖力
@export var frenzy_gain := 5.0
## 連鎖每多一層，額外再加多少
@export var frenzy_chain_bonus := 6.0
@export var frenzy_duration := 8.0
## 夜行中球放大幾倍
@export var frenzy_ball_scale := 1.6
## 夜行中的投球冷卻（秒）
@export var frenzy_cooldown := 0.2

@export_group("大將")
## 每幾波出一隻大將，設 0 就不出
@export var boss_every := 5
@export var boss_hp := 3
@export var boss_scale := 2.5
@export var boss_speed := 0.55
## 大將站在最後一排後面多遠
@export var boss_gap := 2.4
## 大將走過警戒線滅幾盞燈籠
@export var boss_line_damage := 2
## 大將倒下時的衝擊波
@export var boss_shock_radius := 3.6
@export var boss_shock_impulse := 6.0
@export var boss_shock_up := 3.5
## 打倒大將加多少妖力
@export var boss_frenzy_gain := 30.0

@export_group("出場")
@export var spawn_z := -33.0
## 從神社門口跑到隊形位置要幾秒
@export var emerge_time := 1.1
## 每一排晚幾秒出門
@export var emerge_row_gap := 0.3
@export var cols := 4
@export var col_spacing := 1.1
@export var row_spacing := 1.4
@export var start_kinds := 2
@export var waves_per_new_kind := 1
## 這一格跟左邊或前面那隻同類的機率
@export var same_neighbor_chance := 0.45
## 每過一關少多少，後面同類會被隔得更開
@export var same_neighbor_step := 0.04
@export var first_wave_delay := 0.8
## 第幾關開始整隊左右搖擺、搖多寬、多快
@export var sway_from_round := 4
@export var sway_width := 0.35
@export var sway_speed := 1.6

@export_group("關卡與球數")
@export var rounds_per_night := 10
## 每關的球數 = 妖怪對數 × balls_per_pair（進位）+ balls_base
@export var balls_per_pair := 0.5
@export var balls_base := 5
## 每過一夜少給幾顆，最少留幾顆
@export var balls_less_per_night := 3
@export var balls_min := 3
## 大將關多給幾顆
@export var boss_extra_balls := 3
## 連鎖每到這個數字的倍數就撿回一顆球
@export var chain_refund := 4
## 每關最多撿回幾顆
@export var refund_max := 1
## 最後一球停下來後幾秒，剩下的妖怪衝過來
@export var rush_delay := 0.7
@export var rush_speed := 13.0
@export var round_end_delay := 1.5

@export_group("符咒（局內累加，這裡是起始值）")
@export var extra_balls := 0
@export var ball_scale := 1.0
## 連鎖到幾的倍數會劈雷，0 就是沒有
@export var thunder_chain := 0
## 每關前幾球帶分身
@export var clone_throws := 0
## 被打飛的妖怪往同類飛的加速度
@export var fate_pull := 0.0
@export var fate_range := 4.0
## 球撞護欄後加速幾成
@export var bank_boost := 0.0
## 每次封印讓妖怪停幾秒
@export var ice_time := 0.0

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

@export_group("鏡頭")
## 用哪一組鏡頭（0 起算）。各組的數字在 shrine_scene.gd 的 CAM_PRESETS，5 是定案的 F
@export var cam_preset := 5

@export_group("球")
@export var ball_radius := 0.45
@export var ball_mass := 6.0
@export var ball_speed := 17.0
@export var ball_start_z := 3.2
## 投球冷卻（秒）
@export var throw_cooldown := 1.0
## 手指拖過半個螢幕寬時的瞄準角度（度）
@export var aim_max_degrees := 13.0
## 出手後左右拐彎的加速度
@export var steer_accel := 9.0
## 出手後最多能拐彎幾秒
@export var steer_time := 2.5
@export var ball_lifetime := 6.0

@export_group("妖怪")
@export var yokai_mass := 1.5
@export var advance_speed := 1.5
## 每過一波加多少。這是最主要的難度旋鈕（用 tools/sim.sh 量過）
@export var advance_speed_step := 0.35
@export var advance_speed_max := 12.0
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

@export_group("封印與連鎖")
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
@export var lives := 3

@export_group("百鬼夜行")
@export var frenzy_max := 300.0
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
@export var start_rows := 2
@export var max_rows := 4
@export var waves_per_new_row := 4
@export var start_kinds := 3
@export var waves_per_new_kind := 2
## 這一格跟左邊或前面那隻同類的機率
@export var same_neighbor_chance := 0.45
@export var wave_interval := 10.0
@export var wave_interval_step := 0.3
@export var wave_interval_min := 6.0
## 場上清空後，下一波最多再等幾秒
@export var empty_field_delay := 1.2
@export var first_wave_delay := 0.8

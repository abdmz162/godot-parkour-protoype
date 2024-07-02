extends CharacterBody3D

# constants and variables
const TOP_SPEED = 20
const GRAVITY = 60
const JUMP_VELOCITY=30
const GROUND_FRICTION=0.9
const AIR_DRAG=0.85
const wall_jump_speed=21
@onready var ledge_holder=%LedgeHolder
@onready var ledge_ray_fwd=%LedgeRaycastFwd
@onready var ledge_ray_dwd=%LedgeHolder/LedgeRaycastDwd
@onready var ledge_marker=%LedgeHolder/MeshInstance3D
@onready var ledge_confirmer=%LedgeConfirmer
@onready var player_top=%PlayerTop
var hanging=false
var is_sprinting=false
var ledge_offset=3
var mouse_sensitivity=0.001
var previous_grapple_distance=0
var skip_first_iter=false
var current_grapple_distance=0
var stored_x_vel=0
var stored_z_vel=0
var horizontal_speed_fraction=0.7
var grapple_direction=Vector3.ZERO
var is_grappling=false
var current_rotation=0
var locked_rotation_orientation=0
var target_rotation=0 
var grapple_hook_position=Vector3.ZERO
var current_position=Vector3.ZERO
var target_velocity = Vector3.ZERO
var wall_jump_direction = Vector3.ZERO
var WALL_FRICTION=0.9
var rotation_180=false
var wall_run_direction=Vector3.ZERO
var wall_run_speed=TOP_SPEED*3
var is_ledge=false
var is_wallrunning=false
var is_crouching=false
var is_sliding=false
var slide_delta=0



func _input(event):
	#camera rotation functionality
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		rotation_180=false
		rotate_y(-event.relative.x * mouse_sensitivity)
		$Camera3D.rotation_degrees.x -= event.relative.y * mouse_sensitivity*100
		$Camera3D.rotation_degrees.x = clamp($Camera3D.rotation_degrees.x,-80, 80)
		%GunRay.force_raycast_update()
	

func _ready():
	#capturing mouse on startup
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_delta):
	# Get the current FPS
	var fps = Engine.get_frames_per_second()
	%HUD/FPSmeter.text=str(fps)+"FPS"
	
func shoot():
	var is_colliding=%GunRay.is_colliding()
	%HUD/ShotObject.text="\n"+str(is_colliding)
	if is_colliding:
		%HUD/ShotObject.text="\n"+str(is_colliding)+"\n"+str(%GunRay.get_collider())

func rotate_smoothly(target_angle, speed, delta):
	rotation.y = lerp_angle(rotation.y, target_angle, speed * delta)
	

func detect_ledge():
	if ledge_ray_fwd.is_colliding() and not ledge_confirmer.is_colliding():
		var hit_point_fwd=ledge_ray_fwd.get_collision_point()
		var ledge_check_point=hit_point_fwd+Vector3(0,ledge_offset,0)
		ledge_holder.global_transform.origin=ledge_check_point
		if ledge_ray_dwd.is_colliding():
			ledge_marker.global_transform.origin=ledge_ray_dwd.get_collision_point()
			ledge_marker.show()
		return true
	else:
		ledge_marker.hide()
		return false
			
		
	
func _physics_process(delta):
	#escape key functionality
	if Input.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	#var tween=null
	if is_on_floor():
		target_velocity.y=0
		target_velocity.x=0
		target_velocity.z=0
		stored_x_vel=0
		stored_z_vel=0
	
	current_rotation=rotation.y
	current_position=get_global_position()
	var input = Input.get_vector("move_back", "move_forward", "move_left", "move_right")
	var movement_dir = get_basis() * Vector3(input.x, 0, input.y*horizontal_speed_fraction)
	transform = transform.orthonormalized()
	
	target_velocity.x = movement_dir.x*TOP_SPEED
	target_velocity.z = movement_dir.z*TOP_SPEED
	if Input.is_action_pressed("sprint"):
		is_sprinting=true
		target_velocity.x*=2
		target_velocity.z*=2
	else:
		is_sprinting=false
	#jump functionality
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		target_velocity.y=JUMP_VELOCITY
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
	
	
	if Input.is_action_just_pressed("jump") and (is_ledge or hanging):
		target_velocity.y=0
		velocity.y=0
		stored_x_vel=0
		stored_z_vel=0
		var tween=get_parent().get_tree().create_tween()	
		tween.tween_property(self,"position",ledge_marker.global_transform.origin+Vector3(0,0.3,0)+movement_dir.normalized(),0.2)
		is_ledge=false
	
	#crouching mechanic
	if is_on_floor() and Input.is_action_just_pressed("crouch_n_slide") and not is_sprinting and not is_crouching:
		is_crouching=true
		$AnimationPlayer.play("standing_to_crouch")
		$CollisionShapeStanding.disabled=true
		$CollisionShapeCrouching.disabled=false
		
	elif ((is_on_floor() and Input.is_action_just_released("crouch_n_slide") or Input.is_action_pressed("jump"))or is_sprinting) and is_crouching:
		is_crouching=false
		if not %CrouchObstacleChecker.is_colliding():
			$AnimationPlayer.play_backwards("standing_to_crouch")
			$CollisionShapeStanding.disabled=false
			$CollisionShapeCrouching.disabled=true
	if not %CrouchObstacleChecker.is_colliding() and not is_crouching:
		pass
	#sliding mechanic
	if is_on_floor() and Input.is_action_just_pressed("crouch_n_slide") and is_sprinting and not is_crouching:
		$AnimationPlayer.play("stand_to_slide")
		is_sliding=true
		slide_delta=Time.get_ticks_msec()
	elif (Input.is_action_just_released("crouch_n_slide") and not is_crouching and is_sliding) or Time.get_ticks_msec()-slide_delta>=500 and is_sliding:
		is_sliding=false
		$AnimationPlayer.play_backwards("stand_to_slide")
		
	if not is_on_floor(): # If in the air, fall towards the floor. Literally gravity
		target_velocity.y = target_velocity.y - (GRAVITY * delta)
		if not is_sprinting:
			target_velocity.x=clamp((stored_x_vel/2+movement_dir.x*TOP_SPEED/2),-TOP_SPEED,TOP_SPEED)
			target_velocity.z=clamp((stored_z_vel/2+movement_dir.z*TOP_SPEED/2)/2,-TOP_SPEED,TOP_SPEED)
			
		else:
			target_velocity.x=clamp((stored_x_vel/2+movement_dir.x*TOP_SPEED*1.8/2),-TOP_SPEED*1.8,TOP_SPEED*1.8)
			target_velocity.z=clamp((stored_z_vel/2+movement_dir.z*TOP_SPEED*1.8/2)/2,-TOP_SPEED*1.8,TOP_SPEED*1.8)
			
		if is_on_ceiling():
			velocity.y=0
			target_velocity.y = -(GRAVITY * delta)
	
	#mouse click functionality
	if Input.is_action_pressed("click"):
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			shoot()
	
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("grapple") and (not (is_grappling))  and %GrappleRay.is_colliding() and not grapple_direction and not is_crouching:
		is_grappling=true
		grapple_hook_position=Vector3(%GrappleRay.get_collision_point())
		grapple_direction=(grapple_hook_position-current_position).normalized()
		skip_first_iter=true
		
		#previous_grapple_distance=current_position.distance_to(grapple_hook_position)
	
	if is_grappling and not skip_first_iter:
		current_grapple_distance=current_position.distance_to(grapple_hook_position)
		if ((Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("jump")) or (previous_grapple_distance-current_grapple_distance<=0 or current_grapple_distance<0.8)):
			is_grappling=false
			grapple_direction=Vector3.ZERO
			grapple_hook_position=Vector3.ZERO
			current_position=Vector3.ZERO
			target_velocity.y=velocity.y-(GRAVITY*delta)
			stored_x_vel=velocity.x
			stored_z_vel=velocity.z
		previous_grapple_distance=current_grapple_distance
	
	if skip_first_iter:
		previous_grapple_distance=current_position.distance_to(grapple_hook_position)
		skip_first_iter=false
		
	if (is_on_wall and (%LeftLeg.is_colliding() or %RightLeg.is_colliding()) and Input.is_action_just_pressed("walljump") and not(is_on_floor()) and not is_ledge) or (is_wallrunning and Input.is_action_just_pressed("walljump")) and not is_crouching:
		if is_wallrunning:
			is_wallrunning=false
		if %LeftLeg.is_colliding() and %RightLeg.is_colliding():
			target_velocity=%LeftLeg.get_collision_normal(0).normalized()*wall_jump_speed*2
		elif %LeftLeg.is_colliding():
			target_velocity=%LeftLeg.get_collision_normal(0).normalized()*wall_jump_speed
			wall_run_direction=-%LeftLeg.get_collision_normal(0).cross(Vector3.UP).normalized()
			target_velocity+=wall_run_speed*wall_run_direction			
		elif %RightLeg.is_colliding():
			target_velocity=%RightLeg.get_collision_normal(0).normalized()*wall_jump_speed
			wall_run_direction=%RightLeg.get_collision_normal(0).cross(Vector3.UP).normalized()
			target_velocity+=wall_run_speed*wall_run_direction
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
		target_velocity.y+=JUMP_VELOCITY
		#if %LeftLeg.is_colliding() and %RightLeg.is_colliding():
			#rotation_180=true
			#locked_rotation_orientation=current_rotation
			#target_rotation=current_rotation+PI
	if Input.is_action_just_pressed("rotate_by_force"):
		rotation_180=true
		locked_rotation_orientation=current_rotation
		target_rotation=current_rotation+PI
	
	
	if rotation_180==true:
		rotate_smoothly(target_rotation,30,delta)
		if abs(current_rotation-locked_rotation_orientation)==180*PI/180:
			rotation_180=false
	else:
		rotation_180=false
	if not (is_on_floor() or is_grappling) and Input.is_action_pressed("wallrun") and (%LeftLeg.is_colliding() or %RightLeg.is_colliding()) and not is_crouching:
		is_wallrunning=true
		if %RightLeg.is_colliding():
			wall_run_direction=(%RightLeg.get_collision_normal(0).cross(Vector3.UP)).normalized()
			#rotate_x(deg_to_rad(30))
		if %LeftLeg.is_colliding():
			wall_run_direction=-(%LeftLeg.get_collision_normal(0).cross(Vector3.UP)).normalized()
		target_velocity=wall_run_speed*wall_run_direction
		target_velocity.y=velocity.y-(GRAVITY*delta)
		if %LeftLeg.is_colliding() and %RightLeg.is_colliding():
			wall_run_direction=Vector3(0,1,0)
			target_velocity=wall_run_speed*wall_run_direction/2
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
	else:
		is_wallrunning=false
	
		
		
	is_ledge=detect_ledge()
	if is_ledge and player_top.is_colliding():
		hanging=true
	elif not is_ledge and not player_top.is_colliding():
		hanging=false
	if hanging:
		target_velocity.y=0
		velocity.y=0
		stored_x_vel=0
		stored_z_vel=0
	
	# Moving the Character
	velocity = target_velocity
	if is_grappling:
		velocity=grapple_direction*wall_run_speed*0.7
	if is_sliding:
		velocity*=Vector3(1.5,1,1.5)
	#recording for differential distance

	#all kinds of frictional forces
	match is_on_floor():
		true: velocity *= Vector3(GROUND_FRICTION, 1, GROUND_FRICTION)
		false: velocity *= Vector3(AIR_DRAG, 1, AIR_DRAG)

	if is_on_wall():
		velocity.y*=WALL_FRICTION
		
	#friction
	move_and_slide()
	if Input.is_action_pressed("debug"):
		print(is_on_floor(),"velocity(x,y,z)",velocity.x," ",velocity.y," ",velocity.z)

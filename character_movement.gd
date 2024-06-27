extends CharacterBody3D

#general constants
const TOP_SPEED = 10
const GRAVITY = 60
const JUMP_VELOCITY=20
const GROUND_FRICTION=0.9
const AIR_DRAG=0.85
const LEDGE_OFFSET=3
const MOUSE_SENSITIVITY=0.001
const WALL_FRICTION=0.9
const HORIZONTAL_CAMERA_SPEED_FRACTION=0.7
@onready var left_leg=%LeftLeg
@onready var right_leg=%RightLeg
@onready var grapple_ray=%GrappleRay
@onready var ledge_holder=%LedgeHolder
@onready var ledge_ray_fwd=%LedgeRaycastFwd
@onready var ledge_ray_dwd=%LedgeHolder/LedgeRaycastDwd
@onready var ledge_marker=%LedgeHolder/MeshInstance3D
@onready var ledge_confirmer=%LedgeConfirmer
var wall_jump_speed=20
var hanging=false
var is_sprinting=false
var skip_first_iter=false
var is_grappling=false
var rotation_180=false
var is_ledge=false
var wall_run_speed=TOP_SPEED*6
var current_distance=0
var previous_distance=0
var stored_x_vel=0
var stored_z_vel=0
var current_orientation=0
var locked_rotation_orientation=0
var target_rotation=0 
var grapple_hook_position=Vector3.ZERO
var grapple_direction=Vector3.ZERO
var current_position=Vector3.ZERO
var target_velocity = Vector3.ZERO
var wall_jump_direction = Vector3.ZERO
var wall_run_direction=Vector3.ZERO



func _input(event):
	#escape key functionality
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	#camera rotation functionality
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		rotation_180=false
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		$Camera3D.rotation_degrees.x -= event.relative.y * MOUSE_SENSITIVITY*100
		$Camera3D.rotation_degrees.x = clamp($Camera3D.rotation_degrees.x,-80, 80)
	#mouse click functionality
	if event.is_action_pressed("click"):
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			shoot()

func _ready():
	#capturing mouse on startup
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_delta):
	# Get the current FPS
	var fps = Engine.get_frames_per_second()
	%FPSmeter.text=str(fps)+"FPS"
	
func shoot():
	var is_colliding=%GunRay.is_colliding()
	%HUD.text="\n"+str(is_colliding)
	if is_colliding:
		%HUD.text="\n"+str(is_colliding)+"\n"+str(%GunRay.get_collider())

func grapple():
	var collision_position=Vector3(%GrappleRay.get_collision_point())
	current_position=get_global_position()
	grapple_direction=(collision_position-current_position).normalized()
	return [grapple_direction,collision_position]

func rotate_smoothly(target_angle, speed, delta):
	rotation.y = lerp_angle(rotation.y, target_angle, speed * delta)

func detect_ledge():
	if ledge_ray_fwd.is_colliding() and not ledge_confirmer.is_colliding():
		var hit_point_fwd=ledge_ray_fwd.get_collision_point()
		var ledge_check_point=hit_point_fwd+Vector3(0,LEDGE_OFFSET,0)
		ledge_holder.global_transform.origin=ledge_check_point
		if ledge_ray_dwd.is_colliding():
			ledge_marker.global_transform.origin=ledge_ray_dwd.get_collision_point()
			ledge_marker.show()
		return true
	else:
		ledge_marker.hide()
		return false
			
		
	
func _physics_process(delta):
	current_orientation=rotation.y
	current_position=get_global_position()
	var input = Input.get_vector("move_back", "move_forward", "move_left", "move_right")
	var movement_dir = get_basis() * Vector3(input.x, 0, input.y*HORIZONTAL_CAMERA_SPEED_FRACTION)
	transform = transform.orthonormalized()
	if is_on_floor():
		target_velocity.y=0
		target_velocity.x=0
		target_velocity.z=0
		stored_x_vel=0
		stored_z_vel=0
	target_velocity.x = movement_dir.x*TOP_SPEED
	target_velocity.z = movement_dir.z*TOP_SPEED
	if Input.is_action_pressed("sprint"):
		is_sprinting=true
		target_velocity.x*=2
		target_velocity.z*=2
	else:
		is_sprinting=false
	if not is_on_floor():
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
	
	#jump functionality
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		target_velocity.y=JUMP_VELOCITY
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
	
	
	if Input.is_action_just_pressed("jump") and is_ledge:
		print("climbin")
		var tween=get_parent().get_tree().create_tween()
		tween.tween_property(self,"position",ledge_marker.global_transform.origin+Vector3(0,0.3,0)+movement_dir.normalized(),0.2)
		is_ledge=false
		
			
	
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("grapple") and (not (is_grappling))  and %GrappleRay.is_colliding() and not grapple_direction:
		is_grappling=true
		grapple_hook_position=Vector3(%GrappleRay.get_collision_point())
		current_position=get_global_position()
		grapple_direction=(grapple_hook_position-current_position).normalized()
		skip_first_iter=true
	if is_grappling and not skip_first_iter:
		current_distance=current_position.distance_to(grapple_hook_position)
		if ((Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("jump")) or (previous_distance-current_distance<=0 or current_distance<0.8)):
			is_grappling=false
			grapple_direction=Vector3.ZERO
			grapple_hook_position=Vector3.ZERO
			current_position=Vector3.ZERO
			target_velocity.y=velocity.y-(GRAVITY*delta)
			stored_x_vel=velocity.x
			stored_z_vel=velocity.z
		previous_distance=current_distance
	
	if skip_first_iter:
		previous_distance=current_position.distance_to(grapple_hook_position)
		skip_first_iter=false
		
	if is_on_wall and (%LeftLeg.is_colliding() or %RightLeg.is_colliding()) and Input.is_action_just_pressed("walljump") and not(is_on_floor()) and not is_ledge:
		if %LeftLeg.is_colliding():
			target_velocity=%LeftLeg.get_collision_normal(0).normalized()*wall_jump_speed
		if %RightLeg.is_colliding():
			target_velocity=%RightLeg.get_collision_normal(0).normalized()*wall_jump_speed
		target_velocity.y+=JUMP_VELOCITY
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
		#if %LeftLeg.is_colliding() and %RightLeg.is_colliding():
			#rotation_180=true
			#locked_rotation_orientation=current_orientation
			#target_rotation=current_orientation+PI
	if Input.is_action_just_pressed("rotate_by_force"):
		rotation_180=true
		locked_rotation_orientation=current_orientation
		target_rotation=current_orientation+PI
	
	if rotation_180==true:
		rotate_smoothly(target_rotation,30,delta)
		if abs(current_orientation-locked_rotation_orientation)==180*PI/180:
			rotation_180=false
	else:
		rotation_180=false
	if not (is_on_floor() or is_grappling) and Input.is_action_pressed("wallrun") and (%LeftLeg.is_colliding() or %RightLeg.is_colliding()):
		if %RightLeg.is_colliding():
			wall_run_direction=(%RightLeg.get_collision_normal(0).cross(Vector3.UP)).normalized()
			
		if %LeftLeg.is_colliding():
			wall_run_direction=-(%LeftLeg.get_collision_normal(0).cross(Vector3.UP)).normalized()
		target_velocity=wall_run_speed*wall_run_direction
		target_velocity.y=velocity.y-(GRAVITY*delta)
		if %LeftLeg.is_colliding() and %RightLeg.is_colliding():
			wall_run_direction=Vector3(0,1,0)
			target_velocity=JUMP_VELOCITY*wall_run_direction*2
		stored_x_vel=target_velocity.x
		stored_z_vel=target_velocity.z
		
	is_ledge=detect_ledge()
	if is_ledge:
		hanging=true
	else:
		hanging=false
	if hanging:
		target_velocity.y=0
		velocity.y=0
		stored_x_vel=0
		stored_z_vel=0
	# Moving the Character
	velocity = target_velocity
	if is_grappling:
		velocity=grapple_direction*30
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

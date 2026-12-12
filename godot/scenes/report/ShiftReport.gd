extends "res://ui/Screen.gd"

func report():
	clear("report")
	header("Смена завершена","ДЕНЬ 01  /  16:00",app.menu)
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",16)
	var success=sim.state.results.filter(func(r):return r.success).size()
	var on_time=sim.state.results.filter(func(r):return r.success and not r.late).size()
	var balance=column(2)
	balance.add_child(label("БАЛАНС КОМПАНИИ",11,MUTED))
	balance.add_child(label(money(sim.state.money),34,GREEN))
	list.add_child(balance)
	var result_row=row(12)
	for pair in [[str(success)+" / "+str(sim.catalog.plan.size()),"Заявки выполнены"],[str(on_time),"Без опозданий"],["+"+str(int(sim.state.points)),"Развитие"]]:
		var stat=column(2)
		fill(stat)
		stat.add_child(label(pair[0],26,WHITE))
		stat.add_child(label(pair[1],11,MUTED))
		result_row.add_child(stat)
	list.add_child(result_row)
	var ledger=panel(list,PANEL,Color.TRANSPARENT,14)
	ledger.add_theme_constant_override("separation",8)
	var earned=0
	var earned_known=true
	var losses=0
	for result in sim.state.results:
		var reward=reward_for(result)
		if reward==null:
			earned_known=false
		else:
			earned+=int(reward)
		losses+=int(result.damage)
	ledger_row(ledger,"Оплата по договорам",int(sim.catalog.contracts),WHITE)
	if earned_known:
		ledger_row(ledger,"Оплата заявок",earned,GREEN)
	else:
		ledger_text(ledger,"Оплата заявок","—",MUTED)
	ledger_row(ledger,"Ущерб по заявкам",-losses,GOLD)
	ledger_row(ledger,"Расходы смены",-int(sim.catalog.expenses),MUTED)
	# Exactly the same eligibility used by the simulation at the end of day.
	if not sim.state.results.is_empty() and sim.state.calls.is_empty() and sim.state.results.all(func(r):return r.success and not r.late):
		ledger_row(ledger,"Премия за надёжность",int(sim.catalog.reliable_reward.cash),GREEN)
	list.add_child(label("ЖУРНАЛ ЗАЯВОК",11,MUTED))
	for result in sim.state.results:
		result_row_view(list,result)
	root.add_child(label("Первая смена завершена. Продолжение кампании пока недоступно.",12,MUTED))
	root.add_child(button("В главное меню",app.menu,true,52))

func plan_for(result: Dictionary) -> Dictionary:
	for item in sim.catalog.plan:
		if int(item.id)==int(result.id):
			return item
	return {}

func reward_for(result: Dictionary):
	if result.has("reward"):
		return int(result.reward)
	if not result.success:
		return 0
	var spec=plan_for(result)
	return int(spec.reward) if spec.has("reward") else null

func ledger_row(parent: Container, title: String, amount: int, color: Color):
	ledger_text(parent,title,money(amount),color)

func ledger_text(parent: Container, title: String, value: String, color: Color):
	var line=row(10)
	var key=label(title,13,MUTED)
	fill(key)
	line.add_child(key)
	line.add_child(inline_label(value,14,color))
	parent.add_child(line)

func result_row_view(parent: Container, result: Dictionary):
	var box=column(5)
	var h=row(10)
	var spec=plan_for(result)
	h.add_child(service_icon(int(spec.service),24) if spec.has("service") else icon("check" if result.success else "warning",24))
	var copy=column(3)
	fill(copy)
	copy.add_child(label(result.title,17))
	var status="Завершено" if result.success else "Не выполнено"
	if result.late:
		status+=" · с опозданием"
	if result.has("completed_minute"):
		var minute=int(result.completed_minute)+8*60
		status="%02d:%02d · %s" % [minute/60,minute%60,status]
	copy.add_child(label(status,11,GREEN if result.success and not result.late else GOLD))
	h.add_child(copy)
	h.add_child(icon("check" if result.success else "warning",20))
	box.add_child(h)
	var amount_row=row(10)
	var reward=reward_for(result)
	var value=result.get("net",int(reward)-int(result.damage) if reward!=null else null)
	var net=label("Итого "+(money(int(value)) if value!=null else "—"),14,GREEN if value!=null and int(value)>=0 else MUTED)
	fill(net)
	amount_row.add_child(net)
	amount_row.add_child(inline_label("Ущерб "+money(result.damage),11,MUTED))
	box.add_child(amount_row)
	var separator=HSeparator.new()
	separator.add_theme_stylebox_override("separator",style(Color("#2b424d"),Color.TRANSPARENT,0,0))
	separator.custom_minimum_size.y=1
	box.add_child(separator)
	parent.add_child(box)

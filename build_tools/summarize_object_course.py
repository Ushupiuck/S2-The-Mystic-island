#!/usr/bin/env python3
"""Inventory object sources against supplied emulator coverage reports."""
from pathlib import Path
import argparse
import json
import os
import re

ROOT=Path(__file__).resolve().parent.parent


def object_pointers(source):
	"""Decode the byte-indexed constructor table in declaration order."""
	entries = []
	for line in source.split('\nObj_Index:', 1)[1].splitlines():
		code = line.partition(';')[0].strip()
		if not code or code.endswith(':'):
			continue
		entry = re.fullmatch(r'dc\.l\s+(\w+)', code, re.I)
		if not entry:
			raise ValueError(f'Unexpected Obj_Index entry at {len(entries):02X}: {code}')
		entries.append(entry[1])
		if len(entries) == 256:
			return {f'{i:02X}': label for i, label in enumerate(entries) if label != 'ObjNull'}
	raise ValueError('Incomplete Obj_Index')


def inventory(source, ids):
	pointers = object_pointers(source)
	includes = set(re.findall(r'^\s*include\s+"(objects/[^"]+)"', source, re.I | re.M))
	rows = []
	for path in sorted((ROOT/'objects').rglob('*.asm')):
		rel = path.relative_to(ROOT).as_posix()
		labels = set(re.findall(r'^\s*(\w+):', path.read_text(encoding='latin1'), re.M))
		object_ids = [i for i, label in pointers.items() if label in labels]
		missing = sorted(set(object_ids)-ids)
		if rel not in includes:
			status = 'outside the main include list'
		elif not object_ids:
			status = 'empty placeholder' if '/Empty Slots/' in rel else 'no placement ID'
		elif not missing:
			status = 'runtime checked'
		elif len(missing) == len(object_ids):
			status = 'not covered'
		else:
			status = 'partial'
		rows.append(dict(file=rel, ids=object_ids, status=status, missing=missing))
	return rows


def read_report(item):
	name, path = item.split('=', 1)
	data = json.loads(Path(path).read_text(encoding='utf-8'))
	if data.get('failures') or data.get('passed') is False:
		raise ValueError(f'{name} reported failures')
	return name, data


def main():
	p=argparse.ArgumentParser(description=__doc__)
	for kind in ('run','boss','demo','conveyor'):
		p.add_argument('--'+kind,action='append',default=[],help='name=report.json')
	p.add_argument('--output', type=Path, required=True,
				   help='Directory for report.json and coverage.md (outside docs)')
	p.add_argument('--require-all', action='store_true',
				   help='Also fail on uncovered IDs outside the selected course cases')
	args=p.parse_args()
	if not (args.run or args.boss or args.demo or args.conveyor):
		p.error('Supply at least one coverage report')
	output=args.output.resolve()
	docs=(ROOT/'docs').resolve()
	if output == docs or docs in output.parents:
		p.error('Generated reports must be written outside docs')
	ids=set();runs=[];bosses=[];demos=[];conveyors=[]
	for name, j in map(read_report, args.run):
		placements = j.get('placements', [])
		checks = j.get('checks', [])
		if not (placements or checks or j.get('case') in ('warp', 'stage')):
			p.error(f'{name} contains no course cases')
		if not all(c['passed'] for c in checks) or not all(c['seen'] for c in placements):
			p.error(f'{name} contains a failed contact or unseen placement')
		observed = set(j.get('executed_ids', []))
		if not observed or not all(re.fullmatch('[0-9A-F]{2}', key) for key in observed):
			p.error(f'{name} has no valid execution record')
		expected = {c['id'] for c in placements}
		if j.get('case') == 'warp':
			restored = 2 if j['primary_mode'] == 2 else 1
			if not (j.get('vanished') and j.get('returned') and j.get('restored_id') == restored):
				p.error(f'{name} did not restore the correct character after the warp')
			expected.add('7A')
		elif j.get('case') == 'stage':
			if not (j.get('stage_player') and j.get('results') and 'returned_zone_act' in j):
				p.error(f'{name} did not complete the stage and return to gameplay')
			expected.update(('04', '96', '97'))
		missing = expected-observed
		if missing:
			p.error(f'{name} did not record required IDs {sorted(missing)}')
		ids.update(observed)
		runs.append({'name':name,**{k:v for k,v in j.items() if k not in ('placements','checks','failures')},
					 'placements':len(j.get('placements',[])),'contacts':len(j.get('checks',[]))})
	for name, j in map(read_report, args.boss):
		# GHZ now records each remaining hit point. Retain earlier capsule reports.
		if 'runtime' in j:
			live = j['runtime']
			assert name.startswith('GHZ-') and live['hits'] == list(range(7, -1, -1)), name
			assert live['boss_deleted'] and live['capsule_open'], name
		else:
			assert j['actual_hits']==8 and j['capsule']['animals'] and j['capsule']['flag']==2, name
		if not name.startswith(('GHZ-', 'EHZ-')):
			p.error('Boss report name must identify GHZ or EHZ')
		bosses.append({'name':name, **j})
	for name, j in map(read_report, args.demo):
		assert len(j['demos'])==4 and all(not d['ended_on_death'] for d in j['demos']),name
		demos.append({'name':name,**j})
	for name, j in map(read_report, args.conveyor):
		assert j['real_lz1_group']==8 and j['carried_pixels']==40,name
		assert all(j[k] for k in ('switch_reversal_persists','controller_jump_detaches','whole_group_unload_reload','vram_sheet_matches')),name
		assert j['underside_response']==('hurt' if j['spiked'] else 'harmless'),name
		conveyors.append({'name':name,**j})
	rows = inventory((ROOT/'md-main.asm').read_text(), ids)
	missing = sorted({i for row in rows if row['status'] in ('partial', 'not covered') for i in row['missing']})
	result={'runs':runs,'bosses':bosses,'demos':demos,'conveyors':conveyors,'files':rows,
			'executed_ids':sorted(ids), 'uncovered_ids':missing, 'limitations':[
				'Inventory reflects current source; supplied reports must come from its matching ROM/listing. This tool does not verify that provenance.',
				'Representative subtypes/contacts with scripted positioning, not exhaustive combinations or a controller-only playthrough.',
				'Gator lifecycle/rendering is checked; its known broken gameplay is not certified.',
				'Boss, demo and conveyor outcomes are supplemental evidence. Only recorded IDs count as execution.',
				'One ID can cover multiple subtypes. Directly dispatched helpers and the title palette controller need independent checks.',
				'Test-only S1 art supplies the small door and shared floor arrangement; water effects use the restored gameplay assets.',
				'Course bank relocations, extra art and LZ2 replacement exist only in the copied test ROM.']}
	output.mkdir(parents=True, exist_ok=True)
	(output/'report.json').write_text(json.dumps(result,indent=2)+'\n', encoding='utf-8')
	try:
		procedure=os.path.relpath(docs/'Testing.md', output).replace(os.sep, '/')
	except ValueError:  # Windows output on a different drive cannot be relative.
		procedure='https://github.com/Ushupiuck/S2-The-Mystic-island/blob/Mystic-Island-(Experimental)/docs/Testing.md'
	lines=['# Object-folder coverage','',
		   'Generated from emulator reports by `build_tools/summarize_object_course.py`.',
		   'Inventory uses current source; input reports require matching ROM/listing provenance.',
		   f'See [the procedure and limits]({procedure}#disposable-object-course) and [recorded results](report.json).','',
		   '| Source file | Object IDs | Uncovered IDs | Coverage |','| --- | --- | --- | --- |']
	lines.extend(f'| `{r["file"]}` | {", ".join(r["ids"]) or "—"} | {", ".join(r["missing"]) or "—"} | {r["status"]} |' for r in rows)
	(output/'coverage.md').write_text('\n'.join(lines)+'\n', encoding='utf-8')
	print(f'Inventoried {len(rows)} sources with {len(missing)} uncovered IDs in included object sources.')
	if args.require_all and missing:
		raise SystemExit(f'Uncovered object IDs {missing}')


if __name__=='__main__':main()

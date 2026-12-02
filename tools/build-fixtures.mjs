// Authored P0 draft material. No network or machine translation is used here.
// Token boundaries are deliberate lexical chunks, not character segmentation.
import { mkdirSync, writeFileSync } from 'node:fs';
const lexicon = {};
function words(rows) {
  for (const row of rows.trim().split('\n')) {
    const [text, jyutping, gloss] = row.split('|');
    if (!text || jyutping === undefined || !gloss) throw Error(row);
    lexicon[text] = { text, jyutping, gloss };
  }
}
words(`食飯|sik6 faan6|eat a meal
一齊|jat1 cai4|together
今晚|gam1 maan5|tonight
我|ngo5|I / me
想|soeng2|want to
同|tung4|with
朋友|pang4 jau5|a friend
我哋|ngo5 dei6|we / us
好耐|hou2 noi6|a long time
冇見|mou5 gin3|haven't seen each other
喇|laa3|particle marking the current situation
所以|so2 ji5|so / therefore
傾吓偈|king1 haa5 gai2|have a chat
佢|keoi5|he / she (our friend here)
六點|luk6 dim2|six o'clock
先|sin1|only then / not until
收工|sau1 gung1|finish work
約咗|joek3 zo2|have arranged to meet
七點|cat1 dim2|seven o'clock
見|gin3|meet / see each other
間|gaan1|classifier for the restaurant
餐廳|caan1 teng1|restaurant
喺|hai2|at / located at
屋企|uk1 kei2|home
附近|fu6 gan6|nearby
行|haang4|walk
幾分鐘|gei2 fan1 zung1|a few minutes
就|zau6|then / as a result
到|dou3|arrive
食完飯|sik6 jyun4 faan6|after finishing the meal
如果|jyu4 gwo2|if
仲有|zung6 jau5|still have
時間|si4 gaan3|time
去|heoi3|go
飲杯茶|jam2 bui1 caa4|have a cup of tea
呀|aa3|friendly question or response particle here
好呀|hou2 aa3|sure / sounds good
你|nei5|you
食|sik6|eat
乜嘢|mat1 je5|what
不如|bat1 jyu4|how about
牛肉麵|ngau4 juk6 min6|beef noodles
啦|laa1|suggestion or settling-a-plan particle here
好喎|hou2 wo3|that sounds good
都|dou1|also
冇食|mou5 sik6|haven't eaten it
幾點|gei2 dim2|what time
咁|gam2|in that case / then
約|joek3|arrange to meet
邊度|bin1 dou6|where
等|dang2|wait / meet up
嗰間|go2 gaan1|that place (restaurant)
門口|mun4 hau2|entrance
即係|zik1 hai6|you mean / that is
上次|soeng6 ci3|last time
係呀|hai6 aa3|yes, that's right
就係|zau6 hai6|is exactly
嘢|je5|thing; with 嗰間, that place here
成日|seng4 jat6|often / all the time
好多人|hou2 do1 jan4|a lot of people
喎|wo3|particle drawing attention to information
唔緊要|m4 gan2 jiu3|no problem / it doesn't matter
早啲|zou2 di1|a bit earlier
霸位|baa3 wai2|save a seat / get a table (colloquial)
咪|mai6|then simply (suggesting an obvious solution)
得|dak1|be okay / work
囉|lo1|particle presenting a natural conclusion
唔該晒|m4 goi1 saai3|thanks very much (for the help)
睇吓|tai2 haa5|let's see
到時|dou3 si4|when the time comes
攰|gui6|tired
下次|haa6 ci3|next time
再算|zoi3 syun3|decide later
咁就|gam2 zau6|then it's settled
好|hou2|okay
一陣|jat1 zan6|in a little while
。||sentence punctuation
，||clause punctuation
？||question punctuation
！||exclamation punctuation`);

const unavailable = { status: 'unavailable', notes: 'Philippine Hokkien equivalent not validated. Dialect and orthography are not assigned; no fallback is claimed.', sources: [] };
const mandarin = (text, pinyin) => ({ text, pinyin, status: 'draft' });
const points = [
  ['meal', 'vocabulary', '食飯', 'eat a meal', 'A common spoken expression for having a meal.'],
  ['together', 'phrase', '一齊', 'together', 'Place before the shared activity.'],
  ['want', 'grammar', '想同朋友…', 'want to … with a friend', '想 expresses a wish; 同 introduces the companion.'],
  ['catchup', 'phrase', '好耐冇見', 'not have seen each other for a long time', 'The people involved are understood from the context.'],
  ['condition', 'grammar', '如果…就…', 'if … then …', 'A condition followed by a result; these are separate occurrences, not one word.'],
  ['suggest', 'grammar', '不如…啦', 'how about …', 'A friendly suggestion rather than an order.'],
  ['finish', 'vocabulary', '收工', 'finish work', '六點先收工 means not finishing until six.'],
  ['place', 'vocabulary', '喺邊度等', 'where to meet', '喺 introduces a location; 邊度 asks where.'],
  ['seat', 'colloquial', '霸位', 'save a seat / get a table', 'Colloquial and situation-dependent; use considerately.']
].map(([id, category, expression, meaning, explanation]) => ({ id, category, expression, meaning, explanation }));

function unit(id, kind, segmented, english, zh, py, speakerID) {
  const tokens = segmented.split('|').map((key, index) => {
    if (!lexicon[key]) throw Error(`Unknown token: ${key}`);
    return { id: `${id}.t${index}`, ...lexicon[key] };
  });
  const result = { id, kind, text: tokens.map(t => t.text).join(''), jyutping: tokens.map(t => t.jyutping).filter(Boolean).join(' '), english,
    mandarin: mandarin(zh, py), hokkien: unavailable, tokens, spans: [] };
  if (speakerID) result.speakerID = speakerID;
  result.spans = tokens.map((t, i) => ({ id: `${id}.s${i}`, start: i, end: i + 1, text: t.text, jyutping: t.jyutping, english: t.gloss, learningPointIDs: [] }));
  if (tokens.length > 1) span(result, 0, tokens.length, english, result.mandarin);
  return result;
}
function span(u, start, end, english, reference, pointIDs = [], explanation) {
  const tokens = u.tokens.slice(start, end);
  const s = { id: `${u.id}.s${start}-${end}`, start, end, text: tokens.map(t => t.text).join(''), jyutping: tokens.map(t => t.jyutping).filter(Boolean).join(' '), english, learningPointIDs: pointIDs };
  if (reference) s.mandarin = reference;
  if (explanation) s.explanation = explanation;
  const existing = u.spans.findIndex(x => x.start === start && x.end === end);
  if (existing >= 0) u.spans[existing] = s; else u.spans.push(s);
}
function combine(id, kind, units) {
  const result = { id, kind, text: units.map(u => u.text).join(''), jyutping: units.map(u => u.jyutping).join(' '), english: units.map(u => u.english).join(' '),
    mandarin: mandarin(units.map(u => u.mandarin.text).join(''), units.map(u => u.mandarin.pinyin).join(' ')), hokkien: unavailable, tokens: [], spans: [] };
  for (const u of units) {
    const offset = result.tokens.length;
    result.tokens.push(...u.tokens.map((t, i) => ({ ...t, id: `${id}.t${offset + i}` })));
    result.spans.push(...u.spans.map(s => ({ ...s, id: `${id}.s${offset + s.start}-${offset + s.end}`, start: offset + s.start, end: offset + s.end })));
  }
  span(result, 0, result.tokens.length, result.english, result.mandarin);
  return result;
}

const seed = unit('meal.v1', 'word', '食飯', 'eat a meal', '吃饭', 'chī fàn');
span(seed, 0, 1, 'eat a meal', seed.mandarin, ['meal']);
const phrase = unit('together.v1', 'phrase', '一齊|食飯', 'eat together', '一起吃饭', 'yìqǐ chī fàn');
span(phrase, 0, 1, 'together', mandarin('一起', 'yìqǐ'), ['together']);
const sentences = [
  unit('p.s1.v1', 'sentence', '今晚|我|想|同|朋友|一齊|食飯|。', 'Tonight, I want to have dinner with a friend.', '今晚我想和朋友一起吃饭。', 'Jīnwǎn wǒ xiǎng hé péngyou yìqǐ chī fàn.'),
  unit('p.s2.v1', 'sentence', '我哋|好耐|冇見|喇|，|所以|想|傾吓偈|。', "We haven't seen each other for a long time, so we want to catch up.", '我们很久没见了，所以想聊聊天。', 'Wǒmen hěn jiǔ méi jiàn le, suǒyǐ xiǎng liáo liáo tiān.'),
  unit('p.s3.v1', 'sentence', '佢|六點|先|收工|，|我哋|約咗|七點|見|。', "My friend doesn't finish work until six, so we've arranged to meet at seven.", '朋友六点才下班，我们约好七点见。', 'Péngyou liù diǎn cái xiàbān, wǒmen yuē hǎo qī diǎn jiàn.'),
  unit('p.s4.v1', 'sentence', '間|餐廳|喺|我|屋企|附近|，|行|幾分鐘|就|到|。', "The restaurant is near my home; it's only a few minutes' walk away.", '餐厅就在我家附近，走几分钟就到了。', 'Cāntīng jiù zài wǒ jiā fùjìn, zǒu jǐ fēnzhōng jiù dào le.'),
  unit('p.s5.v1', 'sentence', '食完飯|，|如果|仲有|時間|，|我哋|就|去|飲杯茶|。', "After dinner, if we still have time, we'll go for a cup of tea.", '吃完饭，如果还有时间，我们就去喝杯茶。', 'Chī wán fàn, rúguǒ hái yǒu shíjiān, wǒmen jiù qù hē bēi chá.')
];
span(sentences[0], 2, 7, 'want to eat together with a friend', mandarin('想和朋友一起吃饭', 'xiǎng hé péngyou yìqǐ chī fàn'), ['want']);
span(sentences[1], 1, 3, "haven't seen each other for a long time", mandarin('好久没见', 'hǎo jiǔ méi jiàn'), ['catchup'], 'The implied participants are “we” in this sentence.');
span(sentences[1], 0, 4, "We haven't seen each other for a long time.", mandarin('我们好久没见了', 'wǒmen hǎo jiǔ méi jiàn le'));
span(sentences[4], 2, 3, 'if', mandarin('如果', 'rúguǒ'), ['condition']);
span(sentences[4], 7, 8, 'then (the result of the condition)', mandarin('就', 'jiù'), ['condition']);
const connected = combine('p.connected.v1', 'passage', sentences.slice(0, 2));
const paragraph = combine('p.paragraph.v1', 'paragraph', sentences);

const turns = [
  ['今晚|一齊|食飯|呀|？', 'Shall we have dinner together tonight?', '今晚一起吃饭吗？', 'Jīnwǎn yìqǐ chī fàn ma?'],
  ['好呀|，|你|想|食|乜嘢|？', 'Sure. What would you like to eat?', '好啊，你想吃什么？', 'Hǎo a, nǐ xiǎng chī shénme?'],
  ['不如|食|牛肉麵|啦|。', 'How about beef noodles?', '不如吃牛肉面吧。', 'Bùrú chī niúròu miàn ba.'],
  ['好喎|，|我|都|好耐|冇食|喇|。', "Sounds good. I haven't had them in ages either.", '好啊，我也很久没吃了。', 'Hǎo a, wǒ yě hěn jiǔ méi chī le.'],
  ['你|幾點|收工|呀|？', 'What time do you finish work?', '你几点下班？', 'Nǐ jǐ diǎn xiàbān?'],
  ['我|六點|先|收工|。', "I don't finish until six.", '我六点才下班。', 'Wǒ liù diǎn cái xiàbān.'],
  ['咁|我哋|約|七點|啦|。', "Then let's meet at seven.", '那我们约七点吧。', 'Nà wǒmen yuē qī diǎn ba.'],
  ['七點|喺|邊度|等|呀|？', 'Where shall we meet at seven?', '七点在哪里等？', 'Qī diǎn zài nǎlǐ děng?'],
  ['喺|你|屋企|附近|嗰間|餐廳|門口|等|啦|。', "Let's meet outside that restaurant near your home.", '在你家附近那家餐厅门口等吧。', 'Zài nǐ jiā fùjìn nà jiā cāntīng ménkǒu děng ba.'],
  ['即係|上次|嗰間|？', 'You mean the one we went to last time?', '就是上次那家吗？', 'Jiù shì shàng cì nà jiā ma?'],
  ['係呀|，|就係|嗰間|。', "Yes, that's the one.", '对，就是那家。', 'Duì, jiù shì nà jiā.'],
  ['嗰間|嘢|成日|好多人|喎|。', 'That place is often really busy, though.', '那家店经常很多人呢。', 'Nà jiā diàn jīngcháng hěn duō rén ne.'],
  ['唔緊要|，|我|早啲|去|霸位|咪|得|囉|。', "No problem. I'll just go a little earlier and get us a table.", '没关系，我早点去占个座就行了。', 'Méi guānxi, wǒ zǎo diǎn qù zhàn ge zuò jiù xíng le.'],
  ['好呀|，|唔該晒|。', 'Great, thanks very much.', '好啊，太谢谢你了。', 'Hǎo a, tài xièxie nǐ le.'],
  ['食完飯|不如|去|飲杯茶|？', 'How about going for tea after dinner?', '吃完饭不如去喝杯茶？', 'Chī wán fàn bùrú qù hē bēi chá?'],
  ['睇吓|到時|幾點|先|啦|。', "Let's see what time it is then.", '到时候先看看几点了吧。', 'Dào shíhou xiān kànkan jǐ diǎn le ba.'],
  ['如果|你|攰|，|我哋|下次|先|去|都|得|。', "If you're tired, we can go another time instead.", '如果你累了，我们下次再去也行。', 'Rúguǒ nǐ lèi le, wǒmen xià cì zài qù yě xíng.'],
  ['好呀|，|到時|再算|啦|。', "Okay, we'll decide then.", '好啊，到时候再说吧。', 'Hǎo a, dào shíhou zài shuō ba.'],
  ['咁就|七點|見|啦|！', "Then I'll see you at seven!", '那就七点见！', 'Nà jiù qī diǎn jiàn!'],
  ['好|，|一陣|見|！', 'Okay, see you soon!', '好，一会儿见！', 'Hǎo, yíhuìr jiàn!']
].map(([seg, en, zh, py], i) => unit(`d.${i % 2 ? 'b' : 'a'}${Math.floor(i / 2) + 1}.v1`, 'turn', seg, en, zh, py, i % 2 ? 'B' : 'A'));
span(turns[2], 0, 1, 'how about', mandarin('不如', 'bùrú'), ['suggest']);
span(turns[4], 2, 3, 'finish work', mandarin('下班', 'xiàbān'), ['finish']);
span(turns[7], 1, 4, 'where to meet', mandarin('在哪里等', 'zài nǎlǐ děng'), ['place']);
span(turns[12], 5, 6, 'get us a table / save seats', mandarin('占个座', 'zhàn ge zuò'), ['seat']);
// Context-dependent readings of 先: earlier occurrences mean “not until”.
for (const [i, tokenIndex] of [[15, 3], [16, 6]]) {
  turns[i].tokens[tokenIndex].gloss = i === 15 ? 'first / before deciding' : 'later / on that occasion';
  turns[i].spans.find(s => s.start === tokenIndex && s.end === tokenIndex + 1).english = turns[i].tokens[tokenIndex].gloss;
}
const stage = (id, kind, title, unitIDs, newLearningPointIDs) => ({ id, kind, title, unitIDs, newLearningPointIDs });
const metadata = { source: 'Bundled P0 author draft based on PROJECT_SPEC.md examples; not native-speaker validated.', promptVersion: 'fixture-1', validationStatus: 'draft' };
const lessons = [
  { id: 'dinner.paragraph.v1', schemaVersion: 1, revision: 1, mode: 'paragraph', title: 'Dinner with a friend', topic: 'Making dinner plans', difficulty: 'Everyday conversation', seedUnitID: seed.id,
    units: [seed, phrase, ...sentences, connected, paragraph], learningPoints: points, metadata,
    stages: [stage('p.1', 'word', 'One useful word', [seed.id], ['meal']), stage('p.2', 'phrase', 'Build a phrase', [phrase.id], ['together']), stage('p.3', 'sentence', 'Say what you want', [sentences[0].id], ['want']), stage('p.4', 'connected', 'Add a reason', [connected.id], ['catchup']), stage('p.5', 'paragraph', 'One complete paragraph', [paragraph.id], ['condition'])] },
  { id: 'dinner.dialogue.v1', schemaVersion: 1, revision: 1, mode: 'dialogue', title: 'Let’s make dinner plans', topic: 'Making dinner plans', difficulty: 'Everyday conversation', seedUnitID: seed.id,
    units: [seed, phrase, ...turns], learningPoints: points, metadata,
    stages: [stage('d.1', 'word', 'Start with a word', [seed.id], ['meal']), stage('d.2', 'phrase', 'Phrase and model sentence', [phrase.id, turns[0].id], ['together']), ...[2, 6, 10, 20].map((n, i) => stage(`d.${i + 3}`, 'dialogue', `${n} turns · ${n / 2} per speaker`, turns.slice(0, n).map(t => t.id), [['suggest'], ['finish'], ['place'], ['seat']][i]))] }
];
// The first two-turn stage introduces question words rather than previewing later suggestions.
points.push({ id: 'question', category: 'vocabulary', expression: '乜嘢', meaning: 'what', explanation: 'Used here to ask what the other person wants to eat.' });
lessons[1].stages[2].newLearningPointIDs = ['question'];
lessons[1].stages[3].newLearningPointIDs = ['suggest', 'finish'];
span(turns[1], 5, 6, 'what (food)', mandarin('什么', 'shénme'), ['question']);
mkdirSync(new URL('../ios/Core/Resources/', import.meta.url), { recursive: true });
writeFileSync(new URL('../ios/Core/Resources/lessons.json', import.meta.url), JSON.stringify({ schemaVersion: 1, lessons }, null, 2) + '\n');
console.log(`Wrote ${lessons.length} lessons, ${lessons.reduce((n, l) => n + l.units.length, 0)} units.`);

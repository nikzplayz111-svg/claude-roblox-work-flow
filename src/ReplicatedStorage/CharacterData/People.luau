--!strict
-- Names and habits for the working people in Professions. Saves store ids, not names, so these
-- lists can change safely, but any change to a name list renames people. Keep the validator green.
local People = {}

People.first = ("Abena,Adaeze,Adrian,Agnes,Ahmed,Akira,Alejandra,Alice,Amara,Amelia,Anders,Andre,Angela,Antonio,Anya,Arjun,Arthur,Astrid,Audrey,August,Ava,Beatrice,Benedict,Bianca,Bilal,Bjorn,Boris,Brigid,Bruno,Camila,"
	.. "Carlos,Carmen,Caroline,Cedric,Chidi,Chiara,Clara,Claudia,Colin,Connor,Curtis,Daniela,David,Deepa,Demetrius,Diana,Diego,Dina,Dmitri,Donovan,Edith,Eduardo,Eleanor,Elena,Elif,Eloise,Emeka,Emilia,Emma,Erik,"
	.. "Esther,Eva,Fatima,Felix,Fernanda,Fiona,Florence,Frances,Francisco,Frank,Freya,Gabriel,Gemma,George,Gloria,Goran,Grace,Greta,Gustavo,Hannah,Harriet,Harry,Hassan,Hector,Helena,Henrik,Hiroshi,Ibrahim,Ida,Igor,"
	.. "Imani,Imogen,Irene,Isaac,Ishaan,Ivan,Ivy,Jamal,James,Jana,Javier,Jean,Joaquin,Johanna,Jonas,Josephine,Joyce,Juan,Judith,Julian,Julia,June,Kamal,Karim,Karin,Katya,Kenji,Khadija,Kofi,Kwame,"
	.. "Laura,Leila,Lena,Leo,Leon,Lillian,Linda,Louis,Lucia,Lucy,Luis,Lukas,Luna,Mabel,Magnus,Mai,Marcus,Margot,Maria,Marina,Mario,Marta,Martin,Mateo,Matilda,Maurice,Mei,Mercy,Miguel,Milan,"
	.. "Mina,Miriam,Mohamed,Monica,Nabil,Nadine,Natasha,Neil,Nia,Nina,Noah,Nora,Norman,Olga,Olive,Oliver,Omar,Oscar,Otis,Otto,Pablo,Paloma,Pascal,Patrick,Paula,Pedro,Penelope,Petra,Philippa,Priya,"
	.. "Rachel,Raj,Ramona,Ravi,Rebecca,Renata,Rita,Robert,Roberto,Rohan,Rosa,Rose,Ruben,Ruth,Salma,Samuel,Sandra,Sanjay,Sara,Sergei,Shreya,Sigrid,Simon,Sofia,Solomon,Sunita,Sven,Sylvia,Takeshi,Tamara,"
	.. "Teresa,Theo,Thomas,Tomas,Ursula,Valentina,Vanessa,Victor,Vijay,Violet,Walter,Wendy,Wilfred,Winston,Xavier,Yasmin,Yusuf,Zainab,Zara,Zoe,Zofia,Zubair,Bruna,Cosmo,Dara,Ebony,Faisal,Gita,Horace,Ines"):split(",")

People.last = ("Abbott,Acosta,Adeyemi,Aguilar,Alvarez,Andersen,Appleby,Bakker,Banerjee,Barros,Bauer,Bello,Bennett,Berg,Bianchi,Boateng,Bose,Bowers,Brennan,Buckley,Burke,Byrne,Cabrera,Campbell,Cardoso,Carlsen,Castillo,Chen,Choi,Clarke,"
	.. "Coleman,Costa,Cunningham,Dalton,Delgado,Desai,Diallo,Dimitrov,Dixon,Doyle,Dubois,Duarte,Eriksen,Espinoza,Farouk,Ferrari,Fischer,Fitzgerald,Flores,Fontaine,Fraser,Fujita,Gallagher,Garcia,Gibson,Goldberg,Gomez,Grant,Guerrero,Gupta,"
	.. "Haddad,Hansen,Harper,Hassan,Henderson,Herrera,Hoffman,Horvat,Huang,Hughes,Ibarra,Iversen,Jansen,Jimenez,Kaur,Keller,Khan,Kim,Kovac,Kowalski,Kumar,Larsen,Leclerc,Lopez,Lund,MacLeod,Mahmoud,Malone,Marino,Mbeki,"
	.. "McCarthy,Mehta,Meyer,Molina,Moreau,Morris,Mueller,Murphy,Mwangi,Navarro,Nguyen,Nielsen,Nwosu,Olsen,Ortega,Osei,Palmer,Patel,Pereira,Popescu,Ramos,Rao,Reyes,Ricci,Rossi,Ruiz,Saito,Salazar,Schmidt,Sharma,"
	.. "Silva,Singh,Sokolov,Suzuki,Takahashi,Tran,Turner,Varga,Vargas,Vasquez,Walsh,Watanabe,Weber,Yamamoto,Yilmaz,Zapata"):split(",")

-- For the researched job lists: names from many more places. No surname here may also be in
-- People.last or in Forge, which is what keeps every full name in the game unique.
People.worldFirst = ("Aaliyah Abdi Adwoa Agnieszka Aiko Ainhoa Akosua Alasdair Alba Aleksi Almaz Amadou Aminata Anahera Andile Anouk Apinya Araceli Ariunaa Arvid Asel Asif Aurelio Awa Ayelet Aylin Azadeh Baraka Batbayar Begonia Benoit Berit Bhavna Binta Bogdan Bongani Caio Catalina Chanda Chiamaka Chloe Ciaran Consuelo Dagny Danika Danilo Dawit Desta Dilnoza Dimitra Duncan Dung Edda Efosa Eglantine Eino Ekaterina Eleni Elodie Emre Eskil Esperanza Etta Farida Fatou Fenna Feodor Fikret Fumiko Gael Galina Gareth Gebre Ghassan Giorgos Gulnara Gwyneth Habiba Hachiro Hamid Haneul Haruka Hedda Hemi Hilde Hine Hoang Hyun Iain Idrissa Ignacio Ilse Ingeborg Ioana Isidora Itzel Iwona Jacinta Jagoda Jiho Jin Joao Jorunn Jovana Kahu Kalani Kamala Kaveh Keoni Kerstin Khalid Kiri Kirsi Klaus Kostas Kwabena Lakshmi Lalita Lamine Laszlo Leilani Lesedi Lihua Linh Ljubica Lorenzo Lucinda Lwazi Maeve Makena Malia Manaia Marcin Marisol Matteo Mehmet Merete Milica Minh Mireille Mirza Moana Moussa Munira Nadira Naledi Nandi Narges Nasrin Nayeli Ngozi Nikos Nilufar Nomvula Noor Nuno Obinna Oksana Olena Olufemi Onur Oyuna Padraig Paavo Parisa Pavel Pilar Piotr Pradeep Qiang Quyen Rahel Rana Rangi Reza Roisin Roza Rustam Saanvi Sade Salvador Samira Sefu Selam Senan Setareh Shanthi Shirin Signe Sione Sipho Siti Slavko Solveig Somchai Soo Stavros Sunil Svetlana Tadeusz Tala Tamar Tane Tariku Tarja Temir Tenzin Thabo Thandiwe Thuy Tiago Tihana Timur Tomoko Torvald Tuan Tui Ulla Uzma Vaclav Vanja Vasile Veikko Vesna Vikram Wairimu Wanjiku Wiremu Xiomara Yael Yaw Yeong Yiannis Yolanda Yosef Zahra Zanele Zdenka Zeynep Zhanna Ziyad Zoltan Zuri"):split(" ")

People.worldLast = ("Abara Abdullahi Achterberg Adomako Aguirre Ahn Akhtar Akiyama Alemu Amundsen Anand Andrade Antonov Aoki Arapoglu Arroyo Asante Aslan Avila Aydin Baatar Babic Balogun Barbosa Barzani Batista Bayram Bekele Belhadj Benitez Bergstrom Bhatt Blaskovic Bondarenko Botha Boukhris Bui Cabral Caruso Cavalli Cerny Chaudhry Chavez Cho Chukwu Cisse Conti Coulibaly Cruz Dang Danjuma Dembele Demir Dhillon Dlamini Dogan Dumitru Dvorak Ekstrom Elmasry Engstrom Escobar Esposito Fagerberg Farkas Fashola Fernando Figueroa Fofanah Fonseca Fukuda Gadot Galvez Gebremariam Ghorbani Gill Gonzaga Greco Grigoryan Gunawan Gustafsson Habibi Hakimi Halvorsen Hamdan Haruna Hashimoto Heikkinen Hernandez Hinds Ho Hosseini Hussain Ibekwe Ignatov Imamura Iqbal Isaksen Ivanova Jafari Jankowski Jayasuriya Johansson Jovanovic Juarez Kamara Kamau Kang Kapoor Karimov Kariuki Kashyap Katsaros Kebede Keita Khumalo Kikuchi Kiplagat Kobayashi Koroma Korhonen Koskinen Kruger Kurt Lam Laurent Leitao Lim Lindgren Loureiro Lukic Mabaso Machado Magalhaes Mahlangu Maina Makinen Maldonado Mansour Marchetti Mazur Mbatha Melnyk Mendes Mishra Moeller Mokoena Morales Moyo Murakami Mutua Nagy Naidoo Nair Ncube Ndiaye Nemeth Ngata Nikolaidis Nilsen Nkosi Nowak Nyambura Obrador Ochieng Oduya Ogawa Ohanian Okonkwo Oliveira Omondi Orozco Ozturk Pak Palacios Papadakis Paredes Parkash Pasternak Pele Pham Pinto Poroshenko Prasad Quispe Rahimi Ramirez Rangihuna Rasmussen Rautio Reddy Riera Rivera Romano Rosenqvist Sahin Sakamoto Salonen Sanogo Sarkar Savic Sepulveda Shevchenko Shimizu Siddiqui Sithole Skov Solheim Soto Sow Stojanovic Suarez Svensson Szabo Tadesse Takeda Tamihana Tavares Tekin Tesfaye Thapa Tkachenko Toure Truong Tshabalala Tuilagi Ueda Ulvang Usman Valdez Vang Vasiliev Velasco Vieira Virtanen Vlahos Vu Wambui Waweru Wijaya Wongsakul Wozniak Yadav Yamada Yang Yoon Yusupov Zaman Zaragoza Zhou Zielinski Zulu"):split(" ")

People.beards = {} :: { [string]: boolean } -- names that may come with a beard or mustache
for name in ("Adrian Ahmed Akira Anders Andre Antonio Arjun Arthur August Benedict Bilal Bjorn Boris Bruno Carlos Cedric Chidi Colin Connor Curtis David Demetrius Diego Dmitri Donovan Eduardo Emeka Erik Felix Francisco Frank Gabriel George Goran Gustavo Harry Hassan Hector Henrik Hiroshi Ibrahim Igor Isaac Ishaan Ivan Jamal James Javier Joaquin Jonas Juan Julian Kamal Karim Kenji Kofi Kwame Leo Leon Louis Luis Lukas Magnus Marcus Mario Martin Mateo Maurice Miguel Milan Mohamed Nabil Neil Noah Norman Oliver Omar Oscar Aleksi Amadou Andile Arvid Asif Aurelio Baraka Batbayar Benoit Bogdan Bongani Caio Danilo Dawit Dung Efosa Eino Emre Eskil Feodor Fikret Ghassan Giorgos Hamid Hemi Hoang Hyun Iain Idrissa Ignacio Joao Kahu Kaveh Keoni Khalid Klaus Kostas Kwabena Lamine Laszlo Lorenzo Lwazi Marcin Matteo Mehmet Mirza Moussa Nikos Nuno Obinna Olufemi Onur Padraig Paavo Pavel Piotr Pradeep Qiang Rangi Reza Rustam Salvador Sefu Senan Sione Sipho Slavko Somchai Stavros Sunil Tadeusz Tane Tariku Temir Thabo Tiago Timur Torvald Tuan Vaclav Vasile Veikko Vikram Wiremu Yaw Yiannis Yosef Ziyad Zoltan Otis Otto Pablo Pascal Patrick Pedro Raj Ravi Robert Roberto Rohan Ruben Samuel Sanjay Sergei Simon Solomon Sven Takeshi Theo Thomas Tomas Victor Vijay Walter Wilfred Winston Xavier Yusuf Zubair Cosmo Faisal Horace"):gmatch("%a+") do
	People.beards[name] = true
end

-- One dry line about each person. Forty people in a job all get a different one.
People.habits = {
	"Hums on every shift.", "Has never been late.", "Keeps a spare sandwich for emergencies.", "Knows everyone by first name.", "Names every tool.", "Works best before sunrise.",
	"Drinks too much coffee.", "Always wears odd socks.", "Trained by a grandparent.", "Refuses to retire.", "Started out by accident.", "Has a story about everything.",
	"Never raises their voice.", "Laughs at bad luck.", "Counts everything twice.", "Writes it all down.", "Can fix a broken radio.", "Talks to pigeons.",
	"Won an award and hid it.", "Saves every ticket stub.", "Learned the job from old books.", "Has worked in nine cities.", "Sings when nervous.", "Always brings snacks.",
	"Never reads the manual.", "Reads every manual twice.", "Collects strange keys.", "Sleeps in on Sundays only.", "Keeps a tidy desk and a messy van.", "Is saving up for a boat.",
	"Has a rival across town.", "Trusts nobody's ladder.", "Always finds the shortcut.", "Remembers every face.", "Lost a dare and kept the haircut.", "Waves at trains.",
	"Has a cat called Boss.", "Carries a lucky coin.", "Takes the hard jobs first.", "Leaves at five on the dot.", "Is taller in person.", "Grew up above the workshop.",
	"Once worked three days straight.", "Prefers the rain.", "Knows a cousin who can help.", "Gives very good advice.", "Gives terrible advice, kindly.", "Hates elevators.",
	"Writes letters by hand.", "Has never lost a glove.", "Plays chess at lunch.", "Always asks one more question.", "Whistles the same four notes.", "Cooks for the whole crew.",
	"Teaches the new starters.", "Left once and came back.", "Has two left feet and dances anyway.", "Is famous on one street.", "Keeps an umbrella in every room.", "Says little and notices plenty.",
	"Tells the same joke daily.", "Can nap anywhere.", "Learned six languages at work.", "Walks to work, even in snow.", "Has a drawer full of batteries.", "Never says never.",
	"Paints on weekends.", "Wins every raffle.", "Is afraid of geese.", "Will not be rushed.", "Rushes everything, somehow perfectly.", "Built their own bicycle.",
	"Has a very loud sneeze.", "Always takes the stairs.", "Owes everyone a coffee.", "Has seen worse.",
}

-- How good they are at it, by rarity.
People.rank = {
	Common = "Trainee %s", Uncommon = "%s", Rare = "Senior %s", Epic = "Expert %s", Legendary = "Master %s", Mythic = "Renowned %s",
	Divine = "World-famous %s", Celestial = "Once-in-a-lifetime %s", Transcendent = "The greatest %s alive", Secret = "Undercover %s",
}

return People

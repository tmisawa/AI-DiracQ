(* AI-DiracQ. A reduced version of DiracQ for Wolfram Language scripts.
   SPDX-License-Identifier: GPL-2.0-only

   Adapted from DiracQ/DiracQV1.m by John Wright and B. Sriram Shastry.
   https://github.com/jgwright1986/DiracQ/tree/06f66cfc933f0306700d79e9f1443c928f40a805

   History: Created in 2013 by John Wright and B. Sriram Shastry. Revised in 2015.
   \[Copyright] Copyright: John Wright and Sriram Shastry, 2013.
   Distributed under GNU General Public License, version 2
   Read the GNU General Public License at:
   http://www.gnu.org/copyleft/gpl.html

   See LICENSE for the text of version 2. This program comes without any warranty.

   AI-DiracQ modifications copyright (C) 2026 Takahiro Misawa.
   Changes in AI-DiracQ:
   2026-04-09  Extracted the core spin and fermion rules. Replaced the
               palette with automatic initialization and fixed ordering.
   2026-04-11  Fixed commutator symbol resolution and a loop involving
               operators with different heads.
   2026-06-10  Included boson and Hubbard X rules and fixed a loop
               when simplifying number operators.
   2026-12-26  Fixed the squaring rule for symbolic Kronecker deltas.
               Updated the distribution notice and source attribution.
*)

(* Suppress General::shdw for the duration of package load. EndPackage[] prepends
   DiracQ` to the caller's $ContextPath, which collides with System`Commutator and
   would otherwise fire a shdw warning that survives a local Quiet on the
   force-creation line. On[General::shdw] is restored at the very bottom of the file. *)
Off[General::shdw];

BeginPackage["DiracQ`"];

(* Force DiracQ`-owned commutator symbols before any usage/Options writes so that
   bare Commutator / AntiCommutator in this package resolve via $ContextPath to
   DiracQ` instead of falling through to a Protected System`Commutator. *)
{DiracQ`Commutator, DiracQ`AntiCommutator};


(* Public symbol declarations *)

Commutator::usage = "Commutator[A,B] = AB-BA.";
AntiCommutator::usage = "AntiCommutator[A,B] = AB+BA.";
ProductQ::usage = "ProductQ[exp] returns True if exp contains noncommutative objects.";
CircleTimes::usage = "A CircleTimes B computes the operator product.";
Organize::usage = "Organize[exp] parses expression into internal representation.";
Humanize::usage = "Humanize[exp] converts internal representation to human-readable form.";
SimplifyQ::usage = "SimplifyQ[exp] simplifies expressions involving operators.";
StandardOrderQ::usage = "StandardOrderQ[exp] reorders operators into standard order.";
OrganizeQ::usage = "OrganizeQ[exp] rearranges organized input into standardized order.";
OrganizedProduct::usage = "OrganizedProduct[exp] simplifies organized input by evaluating products.";
FullOrganize::usage = "FullOrganize[exp] organizes and simplifies an expression.";
CommutatorDefinition::usage = "CommutatorDefinition defines basic commutators of symbols.";
AntiCommutatorDefinition::usage = "AntiCommutatorDefinition defines basic anticommutators of symbols.";
OperatorProduct::usage = "OperatorProduct defines products of symbols.";

b::usage = "b is the bosonic annihilation operator. Requires site index, optional species index.";
b\[Dagger]::usage = "b\[Dagger] is the bosonic creation operator.";
f::usage = "f is the fermionic annihilation operator. Requires site index, optional spin index.";
f\[Dagger]::usage = "f\[Dagger] is the fermionic creation operator.";
X::usage = "X is the Hubbard operator. Arguments: site, ket label, bra label.";
\[Sigma]::usage = "\[Sigma] is the Pauli spin matrix. Arguments: site, coordinate direction, optional spin species.";
Bra::usage = "Bra[x] represents a bra vector.";
Ket::usage = "Ket[x] represents a ket vector.";
Vacuum::usage = "Vacuum represents the vacuum state.";

Operators::usage = "List of symbols recognized as operators.";
SecondaryOperators::usage = "List of derived operators.";
Decomposition::usage = "Specifies commutator or anticommutator decomposition.";
ApplyDefinition::usage = "Option controlling whether definitions are applied.";

x::usage = "x coordinate direction";
y::usage = "y coordinate direction";
z::usage = "z coordinate direction";
n::usage = "n is the number operator.";
\[Delta]::usage = "\[Delta] is the Kronecker delta.";
\[Epsilon]::usage = "\[Epsilon] is the Levi-Civita symbol for {x,y,z}.";
\[Dagger]::usage = "Dagger symbol for creation operators.";
OrganizedExpression::usage = "Option to input preorganized expressions.";
Evaluation::usage = "Option for Kronecker delta evaluation mode.";
Identical::usage = "Option setting for delta Evaluation.";
StandardReordering::usage = "Option controlling standard reordering in Commutator.";
CommutatorRule::usage = "Option setting for commutator decomposition.";
AntiCommutatorRule::usage = "Option setting for anticommutator decomposition.";
default::usage = "Default evaluation mode for Kronecker delta.";
AllSymbols::usage = "Option setting to treat all symbols as noncommutative.";
commutator::usage = "Label for unevaluated commutator.";
anticommutator::usage = "Label for unevaluated anticommutator.";
function::usage = "Internal label for functions of operators.";


Begin["`Private`"];


(* Fixed initialization — replaces GUI palette initialization *)
Operators = {b, b\[Dagger], f, f\[Dagger], X, \[Sigma], Bra, Ket};
SecondaryOperators = {Subscript[n, b], Subscript[n, f], \[Sigma]^Plus, \[Sigma]^Minus};
ApplyDefinition = True;
Decomposition = CommutatorRule;


(* NCM patches *)
Unprotect[NonCommutativeMultiply,Times];
	a_**(b_+c_)=a**b+a**c;
	a_**0=0;
	0**a_=0;
	(a_+b_)**c_=a**c+b**c;1**a_=a;
	1**a_=a;
	a_**1=a;
	(-1)**a_=-a;
	a_**(-1)=-a;
Protect[NonCommutativeMultiply,Times];


(* Commutator *)
Commutator[f_, g_,OptionsPattern[]]:= Module[{l, m, r, nn, s, o, u, t, a, bb, numterms,lengtha,lengthbb,expr1,expr2,final,i,end},
										o=1;
										If[OptionValue[OrganizedExpression],
											a = f;
											bb = g,
											If[Head[f]===List,
												If[Head[g]===List,
													Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
													final=Outer[Commutator,f,g];
													Goto[end],
													Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
													final=Outer[Commutator,f,{g}];
													Goto[end]
												],
												If[Head[g]===List,
													Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
													final=Outer[Commutator,{f},g];
													Goto[end]
												]
											];
											a=OrganizeQ[Organize[f]];
											bb = OrganizeQ[Organize[g]];
										];
										lengtha=Length[a];
										lengthbb=Length[bb];
										Do[expr1[nn]=a[[nn]],
											{nn,lengtha}
										];
										Do[expr2[nn]=bb[[nn]],
											{nn,lengthbb}
										];
										For[nn=1,nn<=lengtha,nn++,
											For[s=1,s<=lengthbb,s++,
												r[o]=combine[expr1[nn],expr2[s]];
												If[Length[expr1[nn][[4]]]==0 ||Length[expr2[s][[4]]]==0,
													r[o]={ReplacePart[r[o],1->0]};
													Goto[skip]
												];
												r[o]=ReplacePart[r[o],4 ->{commutate[expr1[nn][[4]], expr2[s][[4]]]}];
												r[o]=commute[{r[o]}];
												Label[skip];
												If[ApplyDefinition,
													If[OptionValue[StandardReordering],
														r[o]=StandardOrderQ[r[o],OrganizedExpression->True]
													]
												];
												o++
											]
										];
										If[OptionValue[StandardReordering],
											final=StandardOrderQ[final, OrganizedExpression->True]
										];
										If[OptionValue[OrganizedExpression]==True,
											final=Flatten[Table[r[v],{v,o-1}],1],
											final=Sum[Humanize[r[v]],{v,o-1}]
										];
										Label[end];
										Return[final]
									]


(* AntiCommutator *)
AntiCommutator[f_,g_,OptionsPattern[]]:=Module[{l,m,pp,r,nn,s,o,u,t,a,bb,lengtha,lengthbb,end,expr1,expr2,final,i},
							o=1;
							If[OptionValue[OrganizedExpression],
								a = f;
								bb = g,
								If[Head[f]===List,
									If[Head[g]===List,
										Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
										final=Outer[Commutator,f,g];
										Goto[end],
										Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
										final=Outer[Commutator,f,{g}];
										Goto[end]
									],
									If[Head[g]===List,
										Print["Requesting the commutator of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[Commutator, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
										final=Outer[Commutator,{f},g];
										Goto[end]
									]
								];
								a=OrganizeQ[Organize[f]];
								bb = OrganizeQ[Organize[g]];
							];
							lengtha=Length[a];
							lengthbb=Length[bb];
							Do[expr1[nn]=a[[nn]],
								{nn,lengtha}
							];
							Do[expr2[nn]=bb[[nn]],
								{nn,lengthbb}
							];
							For[nn=1,nn<=Length[a],nn++,
								For[s=1,s<=Length[bb],s++,
									r[o]=combine[expr1[nn],expr2[s]];
									If[Length[expr1[nn][[4]]]==0 || Length[expr2[s][[4]]]==0,
										r[o]={ReplacePart[r[o],1->r[o][[1]]*2]};
										Goto[skip]
									];
									r[o]=ReplacePart[r[o],4 ->{anticommutate[expr1[nn][[4]], expr2[s][[4]]]}];
									r[o]=anticommute[{r[o]}];
									Label[skip];
									If[ApplyDefinition,
										r[o]=StandardOrderQ[r[o],OrganizedExpression->True]
									];
									o++
								]
							];
							If[OptionValue[StandardReordering],
											final=StandardOrderQ[final, OrganizedExpression->True]
							];
							If[OptionValue[OrganizedExpression]==True,
								final=Flatten[Table[r[v],{v,o-1}],1],
								final=Sum[Humanize[r[v]],{v,o-1}]
							];
							Label[end];
							Return[final]
						]


(* ProductQ / CircleTimes *)
a_\[CircleTimes]b_:=ProductQ[a,b];
ProductQ[A_, B_] :=Module[{expr1, expr2, i, j, k, term, final, org1, org2, length1,length2,time,end},
						If[Head[A]===List,
							If[Head[B]===List,
								Print["Requesting the product of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[ProductQ, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
								final=Outer[ProductQ,A,B];
								Goto[end],
								Print["Requesting the product of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[ProductQ, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
								final=Outer[ProductQ,A,{B}];
								Goto[end]
							],
							If[Head[B]===List,
								Print["Requesting the product of an array A, with another array B gives an array C consisting of the Mathematica output C = Outer[ProductQ, A, B]. For example if A is an array of length 'a' and B is a scalar the result is an array of length 'a'."];
								final=Outer[ProductQ,{A},B];
								Goto[end]
							]
						];
						org1 = Organize[A];
						org2 = Organize[B];
						length1 = Length[org1];
						length2 = Length[org2];
						Do[expr1[i] = org1[[i]],
							{i, length1}
						];
						Do[expr2[i] = org2[[i]],
							{i, length2}
						];
						k = 1;
						For[i = 1, i <= length1, i++,
							For[j = 1, j <= length2, j++,
								If[ApplyDefinition,
									term[k]=OrganizedProduct[OrganizeQ[{combine[expr1[i], expr2[j]]}]],
									term[k]={combine[expr1[i], expr2[j]]}
								];
								term[k] = StandardOrderQ[term[k],OrganizedExpression->True];
								k++
							]
						];
						final = Sum[Humanize[term[k]], {k, length1 length2}];
						Label[end];
						Return[final]
					]


(* Constants *)
coordinateset={x,y,z};
commuteset={commutate,anticommutate,anticommutator,commutator};
operationsymbols={Times,Sum,Plus,Power,NonCommutativeMultiply};


(* Organize — main parser *)
Organize[A_]:=Module[{bb,c,nn,m,B,F,i,d,lengthB,deferpos},
					B=Expand[A];
					deferpos=Position[B,Defer[x_]];
					While[Length[Position[B,Defer[x_]]]>0,
						deferpos=Position[B,Defer[x_]];
						(* position {} means B itself is Defer[...]; Extract/ReplacePart read {} as an
						   empty position list, so the original one-liner loops forever there *)
						If[deferpos[[1]]==={},
							B=B[[1]],
							B=ReplacePart[B,deferpos[[1]]->Extract[B,deferpos[[1]]][[1]]]
						]
					];
					If[Head[B]===Plus,
						lengthB=Length[B];
						Do[F[m]=B[[m]],{m,lengthB}],
							lengthB=1;
							F[1]=B
					];
					For[i=1,i<=lengthB,i++,
						bb[i]={{{F[i]}},{{1,{},{},{placeholder}}}};
						For[nn=1,nn<=Length[bb[i][[1]]],nn++,
							For[m=1,m<=Length[bb[i][[1]][[nn]]],m++,
								bb[i]=Join[{bb[i][[1]]},{bb[i][[2]]},{nn},{m}];
								While[Length[bb[i][[1]][[nn]]]>0,
									If[Head[bb[i][[1]][[nn]][[m]]]===Times||Head[bb[i][[1]][[nn]][[m]]]===NonCommutativeMultiply,
										bb[i]=TimesandNCMProcedure[bb[i][[1]],bb[i][[2]],bb[i][[3]],bb[i][[4]]]
									];
									If[Length[bb[i][[1]][[nn]]]==0,
										Goto[end];
									];
									If[Head[bb[i][[1]][[nn]][[m]]]===Sum,
										bb[i]=SumProcedure[bb[i][[1]],bb[i][[2]],bb[i][[3]],bb[i][[4]]]
									];
									If[Length[bb[i][[1]][[nn]]]==0,
										Goto[end]
									];
									If[Head[bb[i][[1]][[nn]][[m]]]===Plus,
										bb[i]=PlusProcedure[bb[i][[1]],bb[i][[2]],bb[i][[3]],bb[i][[4]]]
									];
									If[Length[bb[i][[1]][[nn]]]==0,
										Goto[end]
									];
									If[Head[bb[i][[1]][[nn]][[m]]]===Power,
										bb[i]=PowerProcedure[bb[i][[1]],bb[i][[2]],bb[i][[3]],bb[i][[4]]]
									];
									If[Length[bb[i][[1]][[nn]]]==0,
										Goto[end]
									];
									If[!MemberQ[operationsymbols,Head[bb[i][[1]][[nn]][[m]]]],
										bb[i]=TermProcedure[bb[i][[1]],bb[i][[2]],bb[i][[3]],bb[i][[4]]]
									];
									Label[end]
								]
							]
						];
						bb[i]=Delete[bb[i],Position[bb[i],placeholder]]
					];
					d=Flatten[Table[bb[i][[2]],{i,lengthB}],1];
					Do[d[[nn]][[3]]={Simplify[Times@@d[[nn]][[3]]]},
						{nn,Length[d]}
					];
					Return[d]
				]


(* Sub-procedures for Organize *)
TimesandNCMProcedure[A_,C_,n_,p_]:=Module[{bb,d,e,g,ff,m,position,counter,nn},
										counter=0;
										ff=C;
										position=Position[ff[[n]][[4]],placeholder][[p]];
										e=ReplacePart[A,n->Drop[A[[n]],{p}]];
										bb=Table[A[[n]][[p]][[m]],{m,Length[A[[n]][[p]]]}];
										d=Length[bb];
										For[m=1,m<=Length[bb],m++,
											If[MemberQ[operationsymbols,Head[bb[[m]]],Infinity],
												e=ReplacePart[e,n->Insert[e[[n]],bb[[m]],(p+counter)]];
												counter++;
												ff[[n]]=ReplacePart[ff[[n]],4->Insert[ff[[n]][[4]],placeholder,position]];
												position++,
												If[ MemberQ[Operators,Head[bb[[m]]],Infinity]||
													MemberQ[SecondaryOperators,Head[bb[[m]]],Infinity]||
													MemberQ[commuteset,Head[bb[[m]]]]||
													(MemberQ[Operators,AllSymbols]&&!NumberQ[bb[[m]]])||
													Head[bb[[m]]]===function,
														ff[[n]]=ReplacePart[ff[[n]],4->Insert[ff[[n]][[4]],bb[[m]],position]];
														position++,
														If[NumberQ[bb[[m]]],
															ff=MapAt[bb[[m]]*#&,ff,{n,1}],
															ff[[n]]=ReplacePart[ff[[n]],3->Join[ff[[n]][[3]],{bb[[m]]}]]
														]
												]
											]
										];
										ff[[n]]=ReplacePart[ff[[n]],4->Drop[ff[[n]][[4]],Position[ff[[n]][[4]],placeholder][[p+counter]]]];
										Return[{e,ff,n,p}]
									]


TermProcedure[A_,C_,n_,p_]:=Module[{e,ff,powerterm,exponent,term},
								e=MapAt[Drop[#,{p}]&,A,{n}];
								ff=C;
								powerterm=False;
								If[Head[A[[n]][[p]]]===power,
									powerterm=True;
									exponent=A[[n]][[p]][[2]];
									term=A[[n]][[p]][[1]],
									term=A[[n]][[p]]
								];
								If[ MemberQ[Operators,Head[term],Infinity]||
									MemberQ[SecondaryOperators,Head[term],Infinity]||
									MemberQ[commuteset,Head[term]]||
									(MemberQ[Operators,AllSymbols]&&!NumberQ[term])||
									Head[A[[n]][[p]]]===function,
										ff[[n]]=ReplacePart[ff[[n]],4->Insert[ff[[n]][[4]],term,Position[ff[[n]][[4]],placeholder][[p]]]],
										If[NumberQ[term],
											If[powerterm,
												ff=MapAt[Power[term,exponent]*#&,ff,{n,1}],
												ff=MapAt[A[[n]][[p]]*#&,ff,{n,1}]
											],
											If[powerterm,
												ff[[n]]=ReplacePart[ff[[n]],3->Join[ff[[n]][[3]],{Power[term,exponent]}]];
												ff[[n]]=ReplacePart[ff[[n]],4->Drop[ff[[n]][[4]],Position[ff[[n]][[4]],placeholder][[p]]]],
												ff[[n]]=ReplacePart[ff[[n]],4->Drop[ff[[n]][[4]],Position[ff[[n]][[4]],placeholder][[p]]]];
												ff[[n]]=ReplacePart[ff[[n]],3->Join[ff[[n]][[3]],{A[[n]][[p]]}]]
											]
										]
								];
								Return[{e,ff,n,p}]
							]


PowerProcedure[A_,C_,n_,p_]:=Module[{ff,m,e,term,end,k,org,j,operatorfind,product,functoperators},
								functoperators={};
								ff=C;
								term=A[[n]][[p]];
								If[Head[term]===Power&&Head[term[[2]]]===Plus,
									product=1;
									Do[product=product**Power[term[[1]],term[[2]][[k]]],
										{k,Length[term[[2]]]}
									];
									e=ReplacePart[A,{n,p}->product];
									Goto[end],
									e=ReplacePart[A,n->Drop[A[[n]],{p}]];
									If[Head[term[[2]]]===Integer&&term[[2]]>1,
										For[m=1,m<=term[[2]],m++,
											e=ReplacePart[e,n->Insert[e[[n]],term[[1]],p]]
										];
										Do[ff=ReplacePart[ff,{n,4}->Insert[ff[[n]][[4]],placeholder,p]],
											{term[[2]]-1}
										],
										operatorfind=False;
										For[k=1,k<=Length[term],k++,
											org[k]=Organize[term[[k]]];
											For[j=1,j<=Length[org[k]],j++,
												If[Length[org[k][[j]][[4]]]>0,
													operatorfind=True;
													functoperators=Union[functoperators,org[k][[j]][[4]]]
												]
											]
										];
										If[operatorfind,
											e=ReplacePart[e,n->Insert[e[[n]],function[term,functoperators],p]],
											e=ReplacePart[e,n->Insert[e[[n]],power@@term,p]]
										]
									]
								];
							Label[end];
							Return[{e,ff,n,p}]
						]


SumProcedure[A_,C_,n_,p_]:=Module[{m,ff,e,t},
								ff=C;
								For[m=2,m<=Length[A[[n]][[p]]],m++,
									ff[[n]]=ReplacePart[ff[[n]],2->Union[ff[[n]][[2]],{A[[n]][[p]][[m]]}]]
								];
								e=ReplacePart[A,n->ReplacePart[A[[n]],p->A[[n]][[p]][[1]]]];
								Return[{e,ff,n,p}]
							]


PlusProcedure[A_,C_,n_,p_]:=Module[{e,ff,m},
								e=A;
								For[m=1,m<=Length[A[[n]][[p]]],m++,
									e=Insert[e,ReplacePart[A[[n]],p->A[[n]][[p]][[m]]],n+m]
								];
								e=Drop[e,{n}];
								ff=C;
								Do[ff=Insert[ff,C[[n]],n],
									{Length[A[[n]][[p]]]-1}
								];
								Return[{e,ff,n,p}]
							]


(* Humanize *)
Humanize[a_]:=
	Module[{i,k,nn,m,cnum,o,l,t,r,qnum,w,lengtha},
		lengtha=Length[a];
		r=0;
		Do[i[nn]=a[[nn]],
			{nn,1,Length[a]}
		];
		For[nn=1,nn<=lengtha,nn++,
			If[Length[i[nn][[3]]]!=0,
				cnum=Times@@i[nn][[3]],
				cnum=1
			];
			If[Length[i[nn][[4]]]!=0,
				Do[If[Head[i[nn][[4]][[w]]]===function,
					i[nn]=ReplacePart[i[nn],{4,w}->i[nn][[4]][[w]][[1]]
						]
					],
					{w,Length[i[nn][[4]]]}
				];
				If[Length[i[nn][[4]]]==1,
					qnum=i[nn][[4]][[1]],
					qnum=NonCommutativeMultiply@@i[nn][[4]]
				],
				qnum=1
			];
			k[nn]=cnum**qnum;
			If[Length[i[nn][[2]]]!=0,
				k[nn]={k[nn]};
				Do[k[nn]=Append[k[nn],i[nn][[2]][[w]]],
					{w,Length[i[nn][[2]]]}
				];
				k[nn]=Sum@@k[nn]
			]
		];
		For[nn=1,nn<=lengtha,nn++,
			r+=i[nn][[1]]k[nn]];
			r=
					Replace[r,
						{b\[Dagger][i__]**b[i__]->Defer[Subscript[n, b][i]],
						aa__**b\[Dagger][i__]**b[i__]->aa**Defer[Subscript[n, b][i]],
						b\[Dagger][i__]**b[i__]**bb__->Defer[Subscript[n, b][i]]**bb,
						aa__**b\[Dagger][i__]**b[i__]**bb__->aa**Defer[Subscript[n, b][i]]**bb,
						f\[Dagger][i__]**f[i__]->Defer[Subscript[n, f][i]],
						aa__**f\[Dagger][i__]**f[i__]->aa**Defer[Subscript[n, f][i]],
						f\[Dagger][i__]**f[i__]**bb__->Defer[Subscript[n, f][i]]**bb,
						aa__**f\[Dagger][i__]**f[i__]**bb__->aa**Defer[Subscript[n, f][i]]**bb},
					{0,Infinity}
				];
	Return[r]
	]


(* SimplifyQ *)
SimplifyQ[a_,OptionsPattern[]]:=If[OptionValue[OrganizedExpression]==True,
									OrganizedProduct[OrganizeQ[a]],
									Humanize[FullOrganize[a]]
								]


(* OrganizeQ *)
OrganizeQ[A_]:=Module[{B,c,D,j,lengthA,lengthDj4,term1,term2,k,i,permutation},
	lengthA=Length[A];
	Do[D[m]=A[[m]],{m,lengthA}];
	For[j=1,j<=lengthA,j++,
		permutation=1;
		lengthDj4=Length[D[j][[4]]];
		For[i=1,i<=(lengthDj4-1),i++,
			For[k=1,k<=lengthDj4-i,k++,
				term1=D[j][[4]][[k]];
				term2=D[j][[4]][[k+1]];
				If[!QOrderedQ[{term1,term2}],
					If[fermitest[Head[term1]]&&fermitest[Head[term2]],
						permutation*=-1
					];
						D[j]=ReplacePart[D[j],{4,k}->term2];
						D[j]=ReplacePart[D[j],{4,k+1}->term1]
				]
			]
		];
		D[j]=ReplacePart[D[j],1->D[j][[1]]*permutation]
	];
	Return[Table[D[j],{j,lengthA}]]
]


(* OrganizedProduct *)
OrganizedProduct[E_]:=Module[{i,j,k,B,C,D,A,oporg,m,startover,lengthA,replaceterm,numterm,jump,finalop},
						A=E;
						Label[startover];
						lengthA=Length[A];
						Do[B[m]=A[[m]],
							{m,lengthA}
						];
						For[i=1,i\[LessEqual]lengthA,i++,
							If[Length[B[i][[4]]]>1,
								j=1;
								While[j<(Length[B[i][[4]]]),
									If[Head[B[i][[4]][[j]]]===Head[B[i][[4]][[j+1]]],
										If[OperatorProduct[B[i][[4]][[j]],B[i][[4]][[j+1]]]==B[i][[4]][[j]]**B[i][[4]][[j+1]],
											j++,
											Goto[Jump],
											Label[Jump];
											oporg=Organize[OperatorProduct[B[i][[4]][[j]],B[i][[4]][[j+1]]]];
											If[Length[oporg]>1,
												numterm=Length[oporg];
												For[k=1,k\[LessEqual]numterm,k++,
													finalop=ReplacePart[B[i],4->Delete[B[i][[4]],{{j},{j+1}}]];
													replaceterm[k]=combine[finalop,oporg[[k]]];
												];
												A=Delete[A,i];
												For[k=1,k\[LessEqual]numterm,k++,
													A=Insert[A,replaceterm[k],i];
												]
												Goto[startover],
												finalop=Flatten[Insert[Delete[B[i][[4]],{{j},{j+1}}],oporg[[1]][[4]],j]];
												B[i]=combine[B[i],oporg[[1]]];
												B[i]=ReplacePart[B[i],4->finalop];
												j=j+Length[oporg[[1]][[4]]]
											]
										],
										(* else: heads differ — no merge needed, advance and continue *)
										j++
									]
								]
							]
						];
						Return[Table[sumreduce[B[i]],{i,lengthA}]]
					]


(* FullOrganize *)
FullOrganize[A_]:=Module[{},
						If[ApplyDefinition,
							Return[OrganizedProduct[OrganizeQ[Organize[A]]]],
							Return[OrganizeQ[Organize[A]]]
						]
					]


(* StandardOrderQ *)
StandardOrderQ[A_,OptionsPattern[]]:=Module[{B,term1,term2,i,j,Start,lengthB,lengthFik4,F,k,final,end,commutatorterm,o},
										If[MemberQ[Operators,AllSymbols],
											final=A;
											Goto[end]
										];
										If[OptionValue[OrganizedExpression]==True,
											If[ApplyDefinition,
												B=OrganizedProduct[OrganizeQ[A]],
												B=OrganizeQ[A]
											],
											B=FullOrganize[A]
										];
										lengthB=Length[B];
										Do[F[m]={B[[m]]},
											{m,lengthB}
										];
										For[i=1,i<=lengthB,i++,
											Do[F[i]=ReplacePart[F[i],k->sumreduce[F[i][[k]]]],
												{k,Length[F[i]]}
											];
											For[k=1,k<=Length[F[i]],k++,
													If[ !(MemberQ[F[i][[k]][[4]],f[a__]]||
														  MemberQ[F[i][[k]][[4]],f\[Dagger][a__]]||
														  MemberQ[F[i][[k]][[4]],b[a__]]||
														  MemberQ[F[i][[k]][[4]],b\[Dagger][a__]]
														 ),
															Goto[End]
														];
												Label[Start];
												lengthFik4=Length[F[i][[k]][[4]]];
												For[j=1,j<=(lengthFik4-1),j++,
													term1=F[i][[k]][[4]][[j]];
													term2=F[i][[k]][[4]][[j+1]];
													If[ (Head[term1]===f&&Head[term2]===f\[Dagger]),
															F[i]=Insert[F[i],F[i][[k]],k];
															F[i]=Delete[F[i],{{k,4,j},{k,4,j+1}}];
															F[i]=ReplacePart[F[i],{k,3}->Append[F[i][[k]][[3]],\[Delta][term1[[1]],term2[[1]]]]];
															If[Length[term1]===2&&Length[term2]===2,
																F[i]=ReplacePart[F[i],{k,3}->Append[F[i][[k]][[3]],\[Delta][term1[[2]],term2[[2]]]]],
																If[Length[term1]!=Length[term2],
																	Print["Uneven Argument: Two operators of the same type are used with unequal argument length."]
																]
															];
																F[i]=ReplacePart[F[i],{k+1,4,j}->term2];
																F[i]=ReplacePart[F[i],{k+1,4,j+1}->term1];
																F[i]=ReplacePart[F[i],{k+1,1}->F[i][[k+1]][[1]]*-1];
																Goto[Start]
														];
														If[ (Head[term1]===b&&Head[term2]===b\[Dagger]),
																F[i]=Insert[F[i],F[i][[k]],k];
																F[i]=Delete[F[i],{{k,4,j},{k,4,j+1}}];
																F[i]=ReplacePart[F[i],{k,3}->Append[F[i][[k]][[3]],\[Delta][term1[[1]],term2[[1]]]]];
																If[Length[term1]===2&&Length[term2]===2,
																	F[i]=ReplacePart[F[i],{k,3}->Append[F[i][[k]][[3]],\[Delta][term1[[2]],term2[[2]]]]],
																	If[Length[term1]!=Length[term2],
																		Print["Uneven Argument: Two operators of the same type are used with unequal argument length."]
																	]
																];
																F[i]=ReplacePart[F[i],{k+1,4,j}->term2];
																F[i]=ReplacePart[F[i],{k+1,4,j+1}->term1];
																Goto[Start]
														]
													];
												Label[End]
											]
										];
										Do[Do[F[i]=ReplacePart[F[i],k->sumreduce[F[i][[k]]]],
												{k,Length[F[i]]}
											];
											F[i]=OrganizeQ[F[i]],
											{i,lengthB}
										];
										If[OptionValue[OrganizedExpression]==True,
											final=Flatten[Table[F[i],{i,lengthB}],1],
											final=Sum[Humanize[F[i]],{i,lengthB}]
										];
										Label[end];
										Return[final]
									]


	(* QOrderedQ — Boson ordering *)
	QOrderedQ[{b\[Dagger][n__], b[m__]}] := If[Length[{n}] == 2,
										If[({n}[[2]] == {m}[[2]]) === False,
											OrderedQ[{{n}[[2]], {m}[[2]]}],
											If[{n}[[1]] == {m}[[1]] === False,
												OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
											]
										],
										If[{n}[[1]] == {m}[[1]] === False,
											OrderedQ[{{n}[[1]], {m}[[1]]}],
											True
										]
									];

	QOrderedQ[{b[n__], b\[Dagger][m__]}] := If[Length[{n}] == 2,
										If[({n}[[2]] == {m}[[2]]) === False,
											OrderedQ[{{n}[[2]], {m}[[2]]}],
											If[{n}[[1]] == {m}[[1]] === False,
												OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
											]
										],
										If[{n}[[1]] == {m}[[1]] === False,
											OrderedQ[{{n}[[1]], {m}[[1]]}],
											True
										]
									];

	QOrderedQ[{b[n__], b[m__]}] := If[Length[{n}] == 2,
										If[({n}[[2]] == {m}[[2]]) === False,
											OrderedQ[{{n}[[2]], {m}[[2]]}],
											If[({n}[[1]] == {m}[[1]]) === False,
												OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
											]
										],
										OrderedQ[{{n}[[1]], {m}[[1]]}]
									];

	QOrderedQ[{b\[Dagger][n__], b\[Dagger][m__]}] := If[Length[{n}] == 2,
										If[({n}[[2]] == {m}[[2]]) === False,
											OrderedQ[{{n}[[2]], {m}[[2]]}],
											If[({n}[[1]] == {m}[[1]]) === False,
												OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
											]
										],
										OrderedQ[{{n}[[1]], {m}[[1]]}]
									];


	(* QOrderedQ — Fermion ordering *)
QOrderedQ[{f\[Dagger][n__], f[m__]}] := True

QOrderedQ[{f[n__], f\[Dagger][m__]}] := If[Length[{n}] == 2,
									If[({n}[[2]] == {m}[[2]]) === False,
										False,
										If[{n}[[1]] == {m}[[1]] === False,
											OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
										]
									],
									If[({n}[[1]] == {m}[[1]]) === False,
										False,
										True
									]
								];

QOrderedQ[{f[n__], f[m__]}] := If[Length[{n}] == 2,
									OrderedQ[{{{n}[[2]],{n}[[1]]},{ {m}[[2]],{m}[[1]]}}],
									OrderedQ[{n, m}]
								];

QOrderedQ[{f\[Dagger][n__], f\[Dagger][m__]}] := If[Length[{n}] == 2,
									OrderedQ[{{{n}[[2]],{n}[[1]]},{ {m}[[2]],{m}[[1]]}}],
									OrderedQ[{n, m}]
								];


(* QOrderedQ — Pauli ordering *)
QOrderedQ[{\[Sigma][n__], \[Sigma][m__]}] := If[Length[{n}] == 3,
									If[({n}[[3]] == {m}[[3]]) === False,
										OrderedQ[{{n}[[3]], {m}[[3]]}],
											If[{n}[[1]] == {m}[[1]] === False,
												OrderedQ[{{n}[[1]], {m}[[1]]}],
												True
											]
									],
									If[{n}[[1]] == {m}[[1]] === False,
										OrderedQ[{{n}[[1]], {m}[[1]]}],
										True
									]
								];


(* QOrderedQ — Hubbard ordering *)
QOrderedQ[{X[n__], X[m__]}] := If[! (({n}[[1]] == {m}[[1]]) === False),
									True,
									OrderedQ[{{n}, {m}}]
								];


(* QOrderedQ — Bra/Ket ordering *)
QOrderedQ[{a_[seq1__], Ket[seq2__]}] := True;


(* QOrderedQ — Generic fallback for mixed operators (core version) *)
(* Note: pattern variables use seq1__/seq2__ to avoid clashing with the symbol n in Subscript[n, f] *)
QOrderedQ[{a_[seq1__], c_[seq2__]}] := If[(! a === c) &&
									MemberQ[{b, b\[Dagger], f, f\[Dagger], X, \[Sigma], Bra, Ket,
											 Subscript[n, b], Subscript[n, f], \[Sigma]^Plus, \[Sigma]^Minus}, a] &&
									MemberQ[{b, b\[Dagger], f, f\[Dagger], X, \[Sigma], Bra, Ket,
											 Subscript[n, b], Subscript[n, f], \[Sigma]^Plus, \[Sigma]^Minus}, c] &&
										!(MemberQ[{b, b\[Dagger]}, a] && MemberQ[{b, b\[Dagger]}, c]) &&
										!(MemberQ[{f, f\[Dagger]}, a] && MemberQ[{f, f\[Dagger]}, c]) &&
										!(MemberQ[{Bra, Ket}, a] || MemberQ[{Bra, Ket}, c]),
									OrderedQ[{a[seq1], c[seq2]}],
									True
								];


(* QOrderedQ — function ordering *)
QOrderedQ[{a_[i__], function[n_, m_]}] :=If[Commutator[Plus @@ m, a[i]] === 0, OrderedQ[{a[i], function[n, m]}], True]

QOrderedQ[{function[n_, m_], a_[i__]}] := If[Commutator[Plus @@ m, a[i]] === 0, OrderedQ[{function[n, m], a[i]}], True]


(* Internal helper: combine *)
combine[f_,g_]:=Module[{r},
					r={Null,Null,Null,Null};
					r[[1]]=f[[1]]*g[[1]];
					r[[2]]=Union[f[[2]],g[[2]]];
					r[[3]]=f[[3]]*g[[3]];
					r[[4]]=Join[f[[4]],g[[4]]];
					Return[r]
				]


(* commute — evaluates commutators *)
commute[A_]:=Module[{a,bb,c,bc,d,g,h,i,j,k,l,m,nn,pp,o,v,yy,test,t,orgterm,vqnum,term,final,lengthA},
				lengthA=Length[A];
				Do[v[i]={A[[i]]},
					{i,lengthA}
				];
				Label[1];
				For[i=1,i<=lengthA,i++,
					For[j=1,j<=Length[v[i]],j++,
						vqnum=v[i][[j]][[4]];
						For[nn=1,nn<=Length[vqnum],nn++,
							l=1;
							test=False;
							If[Head[vqnum[[nn]]]===commutate,
								If[(Length[vqnum[[nn]][[1]]]>2 || Length[vqnum[[nn]][[2]]]>2) || (Length[vqnum[[nn]][[1]]]==2 && Length[vqnum[[nn]]]==2),
									If[Length[vqnum[[nn]][[1]]]<= Length[vqnum[[nn]][[2]]],
										a=vqnum[[nn]][[1]];
										bc=vqnum[[nn]][[2]],
										a=vqnum[[nn]][[2]];
										bc=vqnum[[nn]][[1]];
										l=-1
									];
									bb=Table[bc[[pp]],{pp,Round[Length[bc]/2]}];
									c=Table[bc[[pp]],{pp,Round[Length[bc]/2]+1,Length[bc]}];
									orgterm=Organize[l (commutate[a,bb]**NonCommutativeMultiply@@Join[{1},c]-NonCommutativeMultiply@@Join[{1},bb]**commutate[c,a])]
								];
								If[Length[vqnum[[nn]][[1]]]==1 && Length[vqnum[[nn]][[2]]]==1,
									If[ApplyDefinition,
										orgterm=OrganizeQ[Organize[CommutatorDefinition[vqnum[[nn]][[1]][[1]],vqnum[[nn]][[2]][[1]]]]],
										orgterm=Organize[commutator[vqnum[[nn]][[1]][[1]],vqnum[[nn]][[2]][[1]]]]
									]
								];
								If[Length[vqnum[[nn]][[1]]]==1 && Length[vqnum[[nn]][[2]]]==2,
									test=True;
									a=vqnum[[nn]][[1]][[1]];
									bb=vqnum[[nn]][[2]][[1]];
									c=vqnum[[nn]][[2]][[2]]
								];
								If[Length[vqnum[[nn]][[2]]]==1 && Length[vqnum[[nn]][[1]]]==2,
									test=True;
									a=vqnum[[nn]][[2]][[1]];
									bb=vqnum[[nn]][[1]][[1]];
									c=vqnum[[nn]][[1]][[2]];
									l=-1
								];
								If[test,
									If[Decomposition===AntiCommutatorRule,
										If[ApplyDefinition,
											orgterm=OrganizeQ[Organize[l (AntiCommutatorDefinition[a,bb]**c-bb**AntiCommutatorDefinition[c,a])]],
											orgterm=Organize[l (anticommutator[a,bb]**c-bb**anticommutator[c,a])]
										],
										If[ApplyDefinition,
											orgterm=OrganizeQ[Organize[l (CommutatorDefinition[a,bb]**c-bb**CommutatorDefinition[c,a])]],
											orgterm=Organize[l (commutator[a,bb]**c-bb**commutator[c,a])]
										]
									]
								];
								term[nn]=Table[v[i][[j]],{Length[orgterm]}];
								For[d=1,d<=Length[orgterm],d++,
									term[nn]=ReplacePart[term[nn],d->ReplacePart[term[nn][[d]],1->term[nn][[d]][[1]] orgterm[[d]][[1]]]];
									term[nn]=ReplacePart[term[nn],d->ReplacePart[term[nn][[d]],3->orgterm[[d]][[3]] term[nn][[d]][[3]]]];
									Do[term[nn]=ReplacePart[term[nn],d->ReplacePart[term[nn][[d]],4->Insert[term[nn][[d]][[4]],orgterm[[d]][[4]][[m]],nn+m-1]]],
										{m,Length[orgterm[[d]][[4]]]}
									];
									term[nn]=ReplacePart[term[nn],d->ReplacePart[term[nn][[d]],4->Drop[term[nn][[d]][[4]],{nn+Length[orgterm[[d]][[4]]]}]]]
								];
								Do[v[i]=Insert[v[i],term[nn][[d]],j+d-1],
									{d,Length[orgterm]}
								];
								v[i]=Drop[v[i],{j+Length[orgterm]}];
								Goto[1]
							]
						]
					]
				];
				final=Flatten[Table[v[i],{i,lengthA}],1];
				Return[final]
			]


(* anticommute — evaluates anticommutators *)
anticommute[A_]:=Module[{a,bb,c,bc,d,g,h,i,j,k,l,m,nn,pp,o,v,yy,go,t,anticomm,comm,lengthA,vqnum,orgterm,term,final,end},
						lengthA=Length[A];
						Do[v[i]={A[[i]]},
							{i,lengthA}
						];
						Label[1];
						l=1;
						For[i=1,i<=lengthA,i++,
							For[j=1,j<=Length[v[i]],j++,
								vqnum=v[i][[j]][[4]];
								For[m=1,m<=Length[vqnum],m++,
									comm=False;
									anticomm=False;
									go=False;
									If[Head[vqnum[[m]]]===anticommutate,
										If[(Length[vqnum[[m]][[1]]]>2||Length[vqnum[[m]][[2]]]>2)||(Length[vqnum[[m]][[1]]]==2&&Length[vqnum[[m]][[2]]]==2),
											go=True;
											If[Length[vqnum[[m]][[1]]]<= Length[vqnum[[m]][[2]]],
												a=vqnum[[m]][[1]];
												bc=vqnum[[m]][[2]],
												a=vqnum[[m]][[2]];
												bc=vqnum[[m]][[1]]
											];
											bb=Table[bc[[pp]],{pp,Round[Length[bc]/2]}];
											c=Table[bc[[pp]],{pp,Round[Length[bc]/2]+1,Length[bc]}];
											orgterm=Organize[commutate[a,bb]**NonCommutativeMultiply@@Join[{1},c]+NonCommutativeMultiply@@Join[{1},bb]**anticommutate[a,c]]
										];
										If[Length[vqnum[[m]][[1]]]==1&&Length[vqnum[[m]][[2]]]==1,
											go=True;
											If[ApplyDefinition,
												orgterm=OrganizeQ[Organize[AntiCommutatorDefinition[vqnum[[m]][[1]][[1]],vqnum[[m]][[2]][[1]]]]],
												orgterm=Organize[anticommutator[vqnum[[m]][[1]][[1]],vqnum[[m]][[2]][[1]]]]
											]
										];
										If[Length[vqnum[[m]][[1]]]==1 && Length[vqnum[[m]][[2]]]==2,
											anticomm=True;
											comm=False;
											go=True;
											a=vqnum[[m]][[1]][[1]];
											bb=vqnum[[m]][[2]][[1]];
											c=vqnum[[m]][[2]][[2]]
										];
										If[Length[vqnum[[m]][[2]]]==1 && Length[vqnum[[m]][[1]]]==2,
											anticomm=True;
											comm=False;
											go=True;
											a=vqnum[[m]][[2]][[1]];
											bb=vqnum[[m]][[1]][[1]];
											c=vqnum[[m]][[1]][[2]]
										]
									];
									If[Head[vqnum[[m]]]==commutate,
										If[(Length[vqnum[[m]][[1]]]>2||Length[vqnum[[m]][[2]]]>2)||(Length[vqnum[[m]][[1]]]==2&&Length[vqnum[[m]][[2]]]==2),
											go=True;
											If[Length[vqnum[[m]][[1]]] <= Length[vqnum[[m]][[2]]],
												a=vqnum[[m]][[1]];
												bc=vqnum[[m]][[2]],
												a=vqnum[[m]][[2]];
												bc=vqnum[[m]][[1]];
												l=-1
											];
											bb=Table[bc[[pp]],{pp,Round[Length[bc]/2]}];
											c=Table[bc[[pp]],{pp,Round[Length[bc]/2]+1,Length[bc]}];
											orgterm=Organize[l (commutate[a,bb]**NonCommutativeMultiply@@Join[{1},c]-NonCommutativeMultiply@@Join[{1},bb]**commutate[c,a])]
										];
										If[Length[vqnum[[m]][[1]]]==1 && Length[vqnum[[m]][[2]]]==1,
											go=True;
											If[ApplyDefinition,
												orgterm=OrganizeQ[Organize[CommutatorDefinition[vqnum[[m]][[1]][[1]],vqnum[[m]][[2]][[1]]]]],
												orgterm=Organize[commutator[vqnum[[m]][[1]][[1]],vqnum[[m]][[2]][[1]]]]
											]
										];
										If[Length[vqnum[[m]][[1]]]==1 && Length[vqnum[[m]][[2]]]==2,
											comm=True;
											anticomm=False;
											go=True;
											a=vqnum[[m]][[1]][[1]];
											bb=vqnum[[m]][[2]][[1]];
											c=vqnum[[m]][[2]][[2]]
										];
										If[Length[vqnum[[m]][[2]]]==1 && Length[vqnum[[m]][[1]]]==2,
											comm=True;
											anticomm=False;
											go=True;
											a=vqnum[[m]][[2]][[1]];
											bb=vqnum[[m]][[1]][[1]];
											c=vqnum[[m]][[1]][[2]];
											l=-1
										]
									];
									If[anticomm,
										If[ApplyDefinition,
											orgterm=OrganizeQ[Organize[AntiCommutatorDefinition[a,bb]**c-bb**CommutatorDefinition[a,c]]],
											orgterm=Organize[anticommutator[a,bb]**c-bb**commutator[a,c]]
										]
									];
									If[comm,
										If[Decomposition===AntiCommutatorRule,
											If[ApplyDefinition,
												orgterm=OrganizeQ[Organize[l (AntiCommutatorDefinition[a,bb]**c-bb**AntiCommutatorDefinition[c,a])]],
												orgterm=Organize[l (anticommutator[a,bb]**c-bb**anticommutator[c,a])]
											],
											If[ApplyDefinition,
												orgterm=OrganizeQ[Organize[l (CommutatorDefinition[a,bb]**c-bb**CommutatorDefinition[c,a])]],
												orgterm=Organize[l (commutator[a,bb]**c-bb**commutator[c,a])]
											]
										]
									];
									term[m]=Table[v[i][[j]],{Length[orgterm]}];
									If[go,
										For[d=1,d<=Length[orgterm],d++,
											term[m]=ReplacePart[term[m],d->ReplacePart[term[m][[d]],1->term[m][[d]][[1]] orgterm[[d]][[1]]]];
											term[m]=ReplacePart[term[m],d->ReplacePart[term[m][[d]],3->orgterm[[d]][[3]]term[m][[d]][[3]]]];
											Do[term[m]=ReplacePart[term[m],d->ReplacePart[term[m][[d]],4->Insert[term[m][[d]][[4]],orgterm[[d]][[4]][[nn]],m+nn-1]]],
												{nn,Length[orgterm[[d]][[4]]]}
											];
											term[m]=ReplacePart[term[m],d->ReplacePart[term[m][[d]],4->Drop[term[m][[d]][[4]],{m+Length[orgterm[[d]][[4]]]}]]]
										];
											Do[v[i]=Insert[v[i],term[m][[d]],j+d-1],
												{d,Length[orgterm]}
											];
											v[i]=Drop[v[i],{j+Length[orgterm]}];
											Goto[1]
									]
								];
								Label[2]
							]
						];
						final=Flatten[Table[v[i],{i,lengthA}],1];
						Return[final]
					]


(* sumreduce *)
sumreduce[a_]:=Module[{l,qq,nn,m,ff,pp,r,t,dterm1,dterm2,diff,sol},
					ff=a;
					If[Head[ff[[3]][[1]]]==Times,
						ff[[3]]=Flatten[ReplacePart[ff[[3]],1->Apply[List,ff[[3]][[1]]]]]
					];
					For[m=1,m<=Length[ff[[3]]],m++,
						Label[1];
						If[Head[ff[[3]][[m]]]===\[Delta],
							ff[[3]][[m]]=Sort[ff[[3]][[m]]];
							dterm1=ff[[3]][[m]][[1]];
							dterm2=ff[[3]][[m]][[2]];
							diff=dterm1-dterm2;
							For[nn=1,nn<=Length[ff[[2]]],nn++,
								If[MemberQ[diff,ff[[2]][[nn]],Infinity] || ff[[2]][[nn]]===diff,
									sol=Solve[diff==0,ff[[2]][[nn]]];
									ff=Replace[ff,sol[[1]],Depth[ff]];
									ff[[2]]=Drop[ff[[2]],{nn}];
									If[m!=Length[ff[[3]]],
										m++;
										Goto[1],
										Goto[2]
									]
								]
							]
						]
					];
					Label[2];
					ff[[3]]={Times@@ff[[3]]};
					Return[ff]
				]


(* CoordinateFind *)
CoordinateFind[\[Alpha]_,\[Beta]_]:=Module[{r},
							If[\[Alpha]===\[Beta],
								Return[{\[Alpha]}],
								r=Drop[coordinateset,Position[coordinateset,\[Alpha]][[1]]];
								r=Drop[r,Position[r,\[Beta]][[1]]];
								Return[r[[1]]]
							]
						]


(* Default operator property definitions *)
	CommutatorDefinition[a_[i__],c_[j__]]:=If[!(a===c) && !((MemberQ[{f,f\[Dagger]},a] && MemberQ[{f,f\[Dagger]},c]) || (MemberQ[{b,b\[Dagger]},a] && MemberQ[{b,b\[Dagger]},c])),
												0
											];

	AntiCommutatorDefinition[a_[i__],c_[j__]]:=If[!(a===c) && !((MemberQ[{f,f\[Dagger]},a] && MemberQ[{f,f\[Dagger]},c]) || (MemberQ[{b,b\[Dagger]},a] && MemberQ[{b,b\[Dagger]},c])),
													2a[i] c[j]
												];

OperatorProduct[a_[i__],c_[j__]]:=a[i]**c[j]

CommutatorDefinition[a_[n__],function[m__]]:=Print["Error: Unknown commutator called!"];
CommutatorDefinition[function[m__],a_[n__]]:=Print["Error: Unknown commutator called!"];

CommutatorDefinition[a_,c_]:=If[MemberQ[Operators,AllSymbols,Infinity],
								a**c-c**a
							];

AntiCommutatorDefinition[a_,c_]:=If[MemberQ[Operators,AllSymbols,Infinity],
									a**c+c**a
								];

fermitest1[a_,c_]:=If[MemberQ[Operators,AllSymbols,Infinity],False];

OperatorProduct[a_,c_]:=If[MemberQ[Operators,AllSymbols,Infinity],a**c];


	(* Hubbard Operators *)
	indexparity[a_,b_]:=Exp[I \[Pi] (a^2+b^2)];

	CommutatorDefinition[X[i_,\[Sigma]1_,\[Sigma]2_],X[j_,\[Sigma]3_,\[Sigma]4_]]:=\[Delta][i,j]**\[Delta][\[Sigma]3,\[Sigma]2]**X[i,\[Sigma]1,\[Sigma]4]-\[Delta][i,j]**\[Delta][\[Sigma]1,\[Sigma]4]**X[i,\[Sigma]3,\[Sigma]2]+(1-\[Delta][i,j]) (1-indexparity[\[Sigma]1,\[Sigma]2])(1-indexparity[\[Sigma]3,\[Sigma]4])/2 X[i,\[Sigma]1,\[Sigma]2]**X[j,\[Sigma]3,\[Sigma]4];

	AntiCommutatorDefinition[X[i_,\[Sigma]1_,\[Sigma]2_],X[j_,\[Sigma]3_,\[Sigma]4_]]:= \[Delta][i,j]**\[Delta][\[Sigma]3,\[Sigma]2]**X[i,\[Sigma]1,\[Sigma]4]+\[Delta][i,j]**\[Delta][\[Sigma]1,\[Sigma]4]**X[i,\[Sigma]3,\[Sigma]2]+(1-\[Delta][i,j]) (1 - (1-indexparity[\[Sigma]1,\[Sigma]2])(1-indexparity[\[Sigma]3,\[Sigma]4])/4) 2 X[i,\[Sigma]1,\[Sigma]2]**X[j,\[Sigma]3,\[Sigma]4];

	OperatorProduct[X[i_,\[Sigma]1_,\[Sigma]2_],X[j_,\[Sigma]3_,\[Sigma]4_]]:=\[Delta][i,j]\[Delta][\[Sigma]2,\[Sigma]3] X[i,\[Sigma]1,\[Sigma]4]-\[Delta][i,j]X[i,\[Sigma]1,\[Sigma]2]**X[j,\[Sigma]3,\[Sigma]4]+X[i,\[Sigma]1,\[Sigma]2]**X[j,\[Sigma]3,\[Sigma]4];

	fermitest[X]:=False;


	(* Bosonic Operators *)
	CommutatorDefinition[b[i_,\[Sigma]1_],b\[Dagger][j_,\[Sigma]2_]]:=\[Delta][\[Sigma]1,\[Sigma]2] \[Delta][i,j];
	CommutatorDefinition[b\[Dagger][i_,\[Sigma]1_],b[j_,\[Sigma]2_]]:=-\[Delta][\[Sigma]1,\[Sigma]2] \[Delta][i,j];
	CommutatorDefinition[b[i_,\[Sigma]1_],b[j_,\[Sigma]2_]]:=0;
	CommutatorDefinition[b\[Dagger][i_,\[Sigma]1_],b\[Dagger][j_,\[Sigma]2_]]:=0;

	CommutatorDefinition[b[i_],b\[Dagger][j_]]:= \[Delta][i,j];
	CommutatorDefinition[b\[Dagger][i_],b[j_]]:= -\[Delta][i,j];
	CommutatorDefinition[b[i_],b[j_]]:=0;
	CommutatorDefinition[b\[Dagger][i_],b\[Dagger][j_]]:=0;

	AntiCommutatorDefinition[b[i_,\[Sigma]1_],b\[Dagger][j_,\[Sigma]2_]]:=\[Delta][\[Sigma]1,\[Sigma]2] \[Delta][i,j]+2 b\[Dagger][j,\[Sigma]2]**b[i,\[Sigma]1];
	AntiCommutatorDefinition[b\[Dagger][i_,\[Sigma]1_],b[j_,\[Sigma]2_]]:=\[Delta][\[Sigma]1,\[Sigma]2] \[Delta][i,j]+2 b\[Dagger][i,\[Sigma]1]**b[j,\[Sigma]2];
	AntiCommutatorDefinition[b[i_,\[Sigma]1_],b[j_,\[Sigma]2_]]:=2 b[i,\[Sigma]1]**b[j,\[Sigma]2];
	AntiCommutatorDefinition[b\[Dagger][i_,\[Sigma]1_],b\[Dagger][j_,\[Sigma]2_]]:=2 b\[Dagger][i,\[Sigma]1]**b\[Dagger][j,\[Sigma]2];

	AntiCommutatorDefinition[b[i_],b\[Dagger][j_]]:= \[Delta][i,j]+2 b\[Dagger][j]**b[i];
	AntiCommutatorDefinition[b\[Dagger][i_],b[j_]]:= \[Delta][i,j]+2 b\[Dagger][i]**b[j];
	AntiCommutatorDefinition[b[i_],b[j_]]:=2 b[i]**b[j];
	AntiCommutatorDefinition[b\[Dagger][i_],b\[Dagger][j_]]:=2 b\[Dagger][i]**b\[Dagger][j];

	OperatorProduct[b[i_],b[i_]]:=b[i]**b[i];
	OperatorProduct[b\[Dagger][i_],b\[Dagger][i_]]:=b\[Dagger][i]**b\[Dagger][i];

	fermitest[b]:=False;
	fermitest[b\[Dagger]]:=False;

	Subscript[n, b][i_]:=b\[Dagger][i]**b[i];
	Subscript[n, b][i_, \[Sigma]_] := b\[Dagger][i, \[Sigma]] ** b[i, \[Sigma]];

	Unprotect[NonCommutativeMultiply];
	Unprotect[Times];
	b[a__]**Ket[Vacuum]:=0;
	Bra[Vacuum]**b\[Dagger][a__]:=0;
	b[a__] Ket[Vacuum]:=0;
	Bra[Vacuum] b\[Dagger][a__]:=0;
	Protect[NonCommutativeMultiply];
	Protect[Times];


	(* Fermionic Operators *)
AntiCommutatorDefinition[f[i_,\[Sigma]1_],f\[Dagger][j_,\[Sigma]2_]]:=\[Delta][i,j]\[Delta][\[Sigma]1,\[Sigma]2];
AntiCommutatorDefinition[f\[Dagger][i_,\[Sigma]1_],f[j_,\[Sigma]2_]]:=\[Delta][i,j]\[Delta][\[Sigma]1,\[Sigma]2];
AntiCommutatorDefinition[f[i_,\[Sigma]1_],f[j_,\[Sigma]2_]]:=0;
AntiCommutatorDefinition[f\[Dagger][i_,\[Sigma]1_],f\[Dagger][j_,\[Sigma]2_]]:=0;

CommutatorDefinition[f[i_,\[Sigma]1_],f\[Dagger][j_,\[Sigma]2_]]:=\[Delta][\[Sigma]1,\[Sigma]2]\[Delta][i,j]-2f\[Dagger][j,\[Sigma]2]**f[i,\[Sigma]1];
CommutatorDefinition[f\[Dagger][i_,\[Sigma]1_],f[j_,\[Sigma]2_]]:= \[Delta][\[Sigma]1,\[Sigma]2]\[Delta][i,j]-2f[j,\[Sigma]2]**f\[Dagger][i,\[Sigma]1];
CommutatorDefinition[f[i_,\[Sigma]1_],f[j_,\[Sigma]2_]]:= -2f[j,\[Sigma]2]**f[i,\[Sigma]1];
CommutatorDefinition[f\[Dagger][i_,\[Sigma]1_],f\[Dagger][j_,\[Sigma]2_]]:= -2f\[Dagger][j,\[Sigma]2]**f\[Dagger][i,\[Sigma]1];

CommutatorDefinition[f[i_],f\[Dagger][j_]]:=\[Delta][i,j]-2f\[Dagger][j]**f[i];
CommutatorDefinition[f\[Dagger][i_],f[j_]]:= \[Delta][i,j]-2f[j]**f\[Dagger][i];
CommutatorDefinition[f[i_],f[j_]]:=-2f[j]**f[i];
CommutatorDefinition[f\[Dagger][i_],f\[Dagger][j_]]:=-2f\[Dagger][j]**f\[Dagger][i];

AntiCommutatorDefinition[f[i_],f\[Dagger][j_]]:=\[Delta][i,j];
AntiCommutatorDefinition[f\[Dagger][i_],f[j_]]:=\[Delta][i,j];
AntiCommutatorDefinition[f[i_],f[j_]]:=0;
AntiCommutatorDefinition[f\[Dagger][i_],f\[Dagger][j_]]:=0;

Unprotect[NonCommutativeMultiply];
Unprotect[Times];
f\[Dagger][a__]**f\[Dagger][a__]:=0;
f[a__]**f[a__]:=0;
f[a__]**Ket[Vacuum]:=0;
Bra[Vacuum]**f\[Dagger][a__]:=0;
f\[Dagger][a__] f\[Dagger][a__]:=0;
f[a__] f[a__]:=0;
f[a__] Ket[Vacuum]:=0;
Bra[Vacuum] f\[Dagger][a__]:=0;
f[m__]**f\[Dagger][m__]**f[m__]:=f[m];
f[m__]**f\[Dagger][m__]**f[m__]**f\[Dagger][m__]:=f[m]**f\[Dagger][m];
Protect[NonCommutativeMultiply];
Protect[Times];

OperatorProduct[f[n__],f[m__]]:=If[Length[{m}]==2,
									If[({n}[[2]]=={m}[[2]])===True,
										If[({n}[[1]]=={m}[[1]])===True,
											0,
											f[n]**f[m]
										],
										f[n]**f[m]
									],
									If[({n}[[1]]=={m}[[1]])===True,
										0,
										f[n]**f[m]
									]
								];

OperatorProduct[f\[Dagger][n__],f\[Dagger][m__]]:=If[Length[{m}]==2,
										If[({n}[[2]]=={m}[[2]])===True,
											If[({n}[[1]]=={m}[[1]])===True,
												0,
												f\[Dagger][n]**f\[Dagger][m]
											],
											f\[Dagger][n]**f\[Dagger][m]
										],
										If[({n}[[1]]=={m}[[1]])===True,
											0,
											f\[Dagger][n]**f\[Dagger][m]
										]
									];

OperatorProduct[f[n__],f\[Dagger][m__]]:=f[n]**f\[Dagger][m];

OperatorProduct[f\[Dagger][n__],f[m__]]:=f\[Dagger][n]**f[m];

OperatorProduct[f[m__],Subscript[n, f][m__]]:=f[m];

fermitest[f]:=True;
fermitest[f\[Dagger]]:=True;

Subscript[n, f][i_]:=f\[Dagger][i]**f[i];
Subscript[n, f][i_, \[Sigma]_] := f\[Dagger][i, \[Sigma]] ** f[i, \[Sigma]];


(* Pauli Matrices *)
CommutatorDefinition[\[Sigma][n__],\[Sigma][m__]]:=Module[{u,i,j},
										If[Length[{m}[[1]]]>0,
											u=1;
											For[i=1,i<=Length[{m}[[1]]],i++,
												u=u**\[Delta][{n}[[1]][[i]],{m}[[1]][[i]]]
											],
											u=\[Delta][{n}[[1]],{m}[[1]]]
										];
										If[Length[{m}]==3,
											Return[\[Delta][{n}[[3]],{m}[[3]]] \[Epsilon][{n}[[2]],{m}[[2]],CoordinateFind[{n}[[2]],{m}[[2]]]] 2 I u (1-\[Delta][{n}[[2]],{m}[[2]],Evaluation->Identical])\[Sigma][{n}[[1]],CoordinateFind[{n}[[2]],{m}[[2]]],{n}[[3]]]],
											Return[\[Epsilon][{n}[[2]],{m}[[2]],CoordinateFind[{n}[[2]],{m}[[2]]]] 2 I u (1-\[Delta][{n}[[2]],{m}[[2]],Evaluation->Identical])\[Sigma][{n}[[1]],CoordinateFind[{n}[[2]],{m}[[2]]]]]
										]
									];

AntiCommutatorDefinition[\[Sigma][i_,\[Alpha]_],\[Sigma][j_,\[Beta]_]]:=OperatorProduct[\[Sigma][i,\[Alpha]],\[Sigma][j,\[Beta]]]+OperatorProduct[\[Sigma][j,\[Beta]],\[Sigma][i,\[Alpha]]];

AntiCommutatorDefinition[\[Sigma][i_,\[Alpha]_,\[Gamma]_],\[Sigma][j_,\[Beta]_,\[Phi]_]]=OperatorProduct[\[Sigma][i,\[Alpha],\[Gamma]],\[Sigma][j,\[Beta],\[Phi]]]+OperatorProduct[\[Sigma][j,\[Beta],\[Phi]],\[Sigma][i,\[Alpha],\[Gamma]]];

OperatorProduct[\[Sigma][i_,\[Alpha]_],\[Sigma][j_,\[Beta]_]]:=If[i===j,
										\[Delta][\[Alpha],\[Beta],Evaluation->Identical]+I \[Epsilon][\[Alpha],\[Beta],CoordinateFind[\[Alpha],\[Beta]]] \[Sigma][i,CoordinateFind[\[Alpha],\[Beta]]],
										\[Sigma][i,\[Alpha]]**\[Sigma][j,\[Beta]]
									]

OperatorProduct[\[Sigma][i_,\[Alpha]_,\[Gamma]_],\[Sigma][j_,\[Beta]_,\[Phi]_]]:=If[i===j && \[Gamma]===\[Phi],
											\[Delta][\[Alpha],\[Beta],Evaluation->Identical]+I \[Epsilon][\[Alpha],\[Beta],CoordinateFind[\[Alpha],\[Beta]]] \[Sigma][i,CoordinateFind[\[Alpha],\[Beta]],\[Gamma]],
											\[Sigma][i,\[Alpha],\[Gamma]]**\[Sigma][j,\[Beta],\[Phi]]
										]

fermitest[\[Sigma]]:=False;

Unprotect[Power];
(\[Sigma]^Plus)[i_]:=\[Sigma][i,x]+I \[Sigma][i,y];
(\[Sigma]^Plus)[i_,\[Alpha]_]:=\[Sigma][i,x,\[Alpha]]+I \[Sigma][i,y,\[Alpha]];
(\[Sigma]^Minus)[i_]:=\[Sigma][i,x]-I \[Sigma][i,y];
(\[Sigma]^Minus)[i_,\[Alpha]_]:=\[Sigma][i,x,\[Alpha]]-I \[Sigma][i,y,\[Alpha]];
Protect[Power];

Unprotect[NonCommutativeMultiply];
Unprotect[Times];
(\[Sigma]^Minus)[a__]**Ket[Vacuum]:=0;
(\[Sigma]^Minus)[a__] Ket[Vacuum]:=0;
Bra[Vacuum]**(\[Sigma]^Plus)[a__]:=0;
Bra[Vacuum] (\[Sigma]^Plus)[a__]:=0;
Protect[NonCommutativeMultiply];
Protect[Times];


(* Bra/Ket minimal consistency *)
fermitest[Bra]:=False;
fermitest[Ket]:=False;


(* Kronecker Delta *)
\[Delta][i_,j_,OptionsPattern[]]:=0/; (!(i===j))&&(OptionValue[Evaluation]===Identical); \[Delta][i_,j_,OptionsPattern[]]:=1/; i===j&&OptionValue[Evaluation]===Identical;
\[Delta][i_,j_,OptionsPattern[]]:=1/; i==j&&OptionValue[Evaluation]===default;
\[Delta][i_,j_,OptionsPattern[]]:=0/;i!=j;\[Delta][i_,-i_,OptionsPattern[]]:=0;
\[Delta][-i_,i_,OptionsPattern[]]:=0;
\[Delta][x,y]:=0;
\[Delta][y,z]:=0;
\[Delta][z,x]:=0;
\[Delta][y,x]:=0;
\[Delta][x,z]:=0;
\[Delta][z,y]:=0;
Unprotect[Power];
(* Pass through the actual options so index substitutions still evaluate. *)
\[Delta][i_, j_, opts : OptionsPattern[]]^2 := \[Delta][i, j, opts];
Protect[Power];


(* Levi-Civita symbol *)
\[Epsilon][x,y,z]:=1;
\[Epsilon][y,z,x]:=1;
\[Epsilon][z,x,y]:=1;
\[Epsilon][x,z,y]:=-1;
\[Epsilon][y,x,z]:=-1;
\[Epsilon][z,y,x]:=-1;
\[Epsilon][a_,a_,b_]:=0;
\[Epsilon][a_,b_,a_]:=0;
\[Epsilon][a_,b_,b_]:=0;


(* Function Options *)
Options[StandardOrderQ] = {OrganizedExpression -> False};
Options[SimplifyQ] = {OrganizedExpression -> False};
Options[\[Delta]] = {Evaluation -> default};
Options[Commutator] = {StandardReordering -> True, OrganizedExpression -> False};
Options[AntiCommutator] = {StandardReordering -> True, OrganizedExpression -> False};


End[];
EndPackage[]

(* Restore General::shdw after package load (paired with Off[] at the top of file).
   EndPackage[] is the call that prepends DiracQ` to the caller's $ContextPath, so
   On[] must come after it to avoid the shadow warning from System`Commutator. *)
On[General::shdw];

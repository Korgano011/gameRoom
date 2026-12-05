//
//  SelectionView.swift
//  dicee-swiftUI
//
//  Created by Thomas Daly on 8/30/26.
//

import SwiftUI

struct SelectionView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Image("background")
                    .resizable()
                    .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        Text("Shut the Box")
                            .font(.largeTitle)
                            .fontWeight(.heavy)
                            .foregroundColor(.white)
                        
                        Text("Choose your game")
                            .font(.title2)
                            .foregroundColor(.white)
                        
                        NavigationLink {
                            ShutTheBoxGameView(tileCount: 9)
                        } label: {
                            Text("9 Tiles")
                                .frame(maxWidth: 250)
                        }
                        .buttonStyle(GameButtonStyle(color: .white))
                        
                        NavigationLink {
                            ShutTheBoxGameView(tileCount: 10)
                        } label: {
                            Text("10 Tiles")
                                .frame(maxWidth: 250)
                        }
                        .buttonStyle(GameButtonStyle(color: .white))
                    }
                    NavigationLink {
                        ShutTheBoxGameView(tileCount: 11)
                    } label: {
                        Text("11 Tiles")
                            .frame(maxWidth: 250)
                    }
                    .buttonStyle(GameButtonStyle(color: .white))
                }
                NavigationLink {
                    ShutTheBoxGameView(tileCount: 12)
                } label: {
                    Text("12 Tiles")
                        .frame(maxWidth: 250)
                }
                .buttonStyle(GameButtonStyle(color: .white))
            }
            .padding()
        }
    }
}


#Preview {
    SelectionView()
}
